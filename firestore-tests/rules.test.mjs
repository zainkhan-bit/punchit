import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, writeBatch, serverTimestamp, Timestamp, collection, getDocs } from 'firebase/firestore';
import { readFileSync } from 'node:fs';

let env;
const ownerA = { uid: 'ownerA', email: 'a@a.pk' };
const ownerB = { uid: 'ownerB', email: 'b@b.pk' };
const ctx = (u) => env.authenticatedContext(u.uid, { email: u.email, firebase: { sign_in_provider: 'password' } }).firestore();
const device = (uid) => env.authenticatedContext(uid, { firebase: { sign_in_provider: 'anonymous' } }).firestore();
const admin = () => env.authenticatedContext('zain', { email: 'zain@punchit.pk', firebase: { sign_in_provider: 'password' } }).firestore();

function signup(db, u, code, extra = {}) {
  const b = writeBatch(db);
  b.set(doc(db, 'tenants', code), {
    name: 'Cafe ' + code, ownerUid: u.uid, ownerEmail: u.email, ownerName: 'X', phone: '0300 1234567', city: 'ISB',
    status: 'pending', plan: 'trial', createdAt: serverTimestamp(), usage: { staff: 1, devices: 0, ordersThisMonth: 0, lastActiveAt: null }, ...extra,
  });
  b.set(doc(db, 'owners', u.uid), { tenantId: code, createdAt: serverTimestamp() });
  b.set(doc(db, 'tenants', code, 'state', 'main'), { json: '{}', updated_at: serverTimestamp() });
  b.set(doc(collection(db, 'tenants', code, 'events')), { at: serverTimestamp(), action: 'Signed up', detail: '', by: u.email });
  return b.commit();
}
const approve = (code, until = Date.now() + 14 * 864e5) =>
  updateDoc(doc(admin(), 'tenants', code), { status: 'active', accessUntil: Timestamp.fromMillis(until), statusReason: '' });

async function linkDevice(uid, code, link) {
  const db = device(uid);
  const b = writeBatch(db);
  b.set(doc(db, 'tenants', code, 'devices', uid), { name: 'Tablet', linkedAt: serverTimestamp(), linkCode: link });
  b.delete(doc(db, 'tenants', code, 'link_codes', link));
  b.set(doc(db, 'device_links', uid), { tenantId: code });
  return b.commit();
}

describe('PunchIt firestore.rules', function () {
  this.timeout(20000);
  before(async () => {
    env = await initializeTestEnvironment({ projectId: 'demo-punchit', firestore: { rules: readFileSync('../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 } });
  });
  after(() => env.cleanup());
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'platform_admins', 'zain'), { role: 'owner' }));
  });

  it('owner signs up a pending restaurant', async () => {
    await assertSucceeds(signup(ctx(ownerA), ownerA, 'AAAAAA'));
  });
  it('cannot sign up as active or with an access date', async () => {
    await assertFails(signup(ctx(ownerA), ownerA, 'AAAAAA', { status: 'active' }));
    await assertFails(signup(ctx(ownerA), ownerA, 'AAAAAA', { accessUntil: Timestamp.fromMillis(Date.now() + 1e10) }));
  });
  it('anonymous users cannot sign up', async () => {
    await assertFails(signup(device('anon'), { uid: 'anon', email: 'anon@x.pk' }, 'AAAAAA'));
  });
  it('one restaurant per owner; a taken code cannot be overwritten', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA');
    await assertFails(signup(ctx(ownerA), ownerA, 'BBBBBB'));
    await assertFails(signup(ctx(ownerB), ownerB, 'AAAAAA'));
  });
  it('pending: owner reads the restaurant but not the workspace', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA');
    await assertSucceeds(getDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA')));
    await assertFails(getDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA', 'state', 'main')));
  });
  it('owner cannot approve or extend their own restaurant', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA');
    await assertFails(updateDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA'), { status: 'active' }));
    await assertFails(updateDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA'), { accessUntil: Timestamp.fromMillis(Date.now() + 1e10) }));
    await assertSucceeds(updateDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA'), { phone: '0311 0000000' }));
  });
  it('restaurants are isolated from each other', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA');
    await signup(ctx(ownerB), ownerB, 'BBBBBB');
    await approve('AAAAAA'); await approve('BBBBBB');
    await assertSucceeds(getDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA', 'state', 'main')));
    await assertFails(getDoc(doc(ctx(ownerB), 'tenants', 'AAAAAA')));
    await assertFails(getDoc(doc(ctx(ownerB), 'tenants', 'AAAAAA', 'state', 'main')));
    await assertFails(updateDoc(doc(ctx(ownerB), 'tenants', 'AAAAAA', 'state', 'main'), { json: 'x' }));
    await assertFails(getDocs(collection(ctx(ownerA), 'tenants')));
  });
  it('platform owner lists all restaurants but cannot read their workspaces', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA'); await approve('AAAAAA');
    await assertSucceeds(getDocs(collection(admin(), 'tenants')));
    await assertFails(getDoc(doc(admin(), 'tenants', 'AAAAAA', 'state', 'main')));
    await assertSucceeds(setDoc(doc(admin(), 'platform_notes', 'AAAAAA'), { notes: 'paid' }));
    await assertFails(getDoc(doc(ctx(ownerA), 'platform_notes', 'AAAAAA')));
    await assertFails(setDoc(doc(ctx(ownerA), 'platform_admins', 'ownerA'), { role: 'owner' }));
  });
  it('device links with a live one-time code and reads only its restaurant', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA'); await approve('AAAAAA');
    await signup(ctx(ownerB), ownerB, 'BBBBBB'); await approve('BBBBBB');
    await assertSucceeds(setDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA', 'link_codes', '123456'),
      { createdAt: serverTimestamp(), expiresAt: Timestamp.fromMillis(Date.now() + 6e5) }));
    await assertFails(linkDevice('dev1', 'AAAAAA', '999999'));
    await assertSucceeds(linkDevice('dev1', 'AAAAAA', '123456'));
    await assertFails(linkDevice('dev2', 'AAAAAA', '123456'));
    await assertSucceeds(getDoc(doc(device('dev1'), 'tenants', 'AAAAAA', 'state', 'main')));
    await assertSucceeds(updateDoc(doc(device('dev1'), 'tenants', 'AAAAAA', 'state', 'main'), { json: '{"a":1}' }));
    await assertFails(getDoc(doc(device('dev1'), 'tenants', 'BBBBBB', 'state', 'main')));
    await assertFails(updateDoc(doc(device('dev1'), 'tenants', 'AAAAAA'), { status: 'active', accessUntil: Timestamp.fromMillis(Date.now() + 1e11) }));
    await assertSucceeds(updateDoc(doc(device('dev1'), 'tenants', 'AAAAAA'), { 'usage.ordersThisMonth': 5 }));
    await assertFails(getDoc(doc(device('stranger'), 'tenants', 'AAAAAA', 'state', 'main')));
  });
  it('expired link codes and codes from owners without access are refused', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA');
    await assertFails(setDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA', 'link_codes', '123456'),
      { createdAt: serverTimestamp(), expiresAt: Timestamp.fromMillis(Date.now() + 6e5) }));
    await approve('AAAAAA');
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'tenants', 'AAAAAA', 'link_codes', '111111'),
      { createdAt: Timestamp.now(), expiresAt: Timestamp.fromMillis(Date.now() - 1000) }));
    await assertFails(linkDevice('dev1', 'AAAAAA', '111111'));
  });
  it('suspended or expired: nobody opens the workspace', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA'); await approve('AAAAAA');
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'tenants', 'AAAAAA', 'link_codes', '123456'),
      { createdAt: Timestamp.now(), expiresAt: Timestamp.fromMillis(Date.now() + 6e5) }));
    await linkDevice('dev1', 'AAAAAA', '123456');
    await updateDoc(doc(admin(), 'tenants', 'AAAAAA'), { status: 'suspended', statusReason: 'unpaid' });
    await assertFails(getDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA', 'state', 'main')));
    await assertFails(getDoc(doc(device('dev1'), 'tenants', 'AAAAAA', 'state', 'main')));
    await assertSucceeds(getDoc(doc(device('dev1'), 'tenants', 'AAAAAA')));
    await approve('AAAAAA', Date.now() - 1000);
    await assertFails(getDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA', 'state', 'main')));
  });
  it('owner removes a device; the device loses access', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA'); await approve('AAAAAA');
    await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'tenants', 'AAAAAA', 'link_codes', '123456'),
      { createdAt: Timestamp.now(), expiresAt: Timestamp.fromMillis(Date.now() + 6e5) }));
    await linkDevice('dev1', 'AAAAAA', '123456');
    await assertSucceeds(getDocs(collection(ctx(ownerA), 'tenants', 'AAAAAA', 'devices')));
    await assertSucceeds(deleteDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA', 'devices', 'dev1')));
    await assertFails(getDoc(doc(device('dev1'), 'tenants', 'AAAAAA', 'state', 'main')));
    await assertSucceeds(getDoc(doc(device('dev1'), 'device_links', 'dev1')));
    await assertSucceeds(deleteDoc(doc(device('dev1'), 'device_links', 'dev1')));
  });
  it('history: owner reads own, cannot fake approvals', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA'); await approve('AAAAAA');
    await assertSucceeds(getDocs(collection(ctx(ownerA), 'tenants', 'AAAAAA', 'events')));
    await assertFails(setDoc(doc(ctx(ownerA), 'tenants', 'AAAAAA', 'events', 'x'), { action: 'Approved', at: serverTimestamp() }));
    await assertSucceeds(setDoc(doc(admin(), 'tenants', 'AAAAAA', 'events', 'y'), { action: 'Approved', at: serverTimestamp() }));
  });
  it('owner deletes their restaurant and account; nobody else can', async () => {
    await signup(ctx(ownerA), ownerA, 'AAAAAA'); await approve('AAAAAA');
    await signup(ctx(ownerB), ownerB, 'BBBBBB');
    await assertFails(deleteDoc(doc(ctx(ownerB), 'tenants', 'AAAAAA', 'state', 'main')));
    await assertFails(deleteDoc(doc(ctx(ownerB), 'tenants', 'AAAAAA')));
    await assertFails(deleteDoc(doc(ctx(ownerB), 'owners', 'ownerA')));
    await assertFails(deleteDoc(doc(device('dev9'), 'tenants', 'AAAAAA', 'state', 'main')));
    const db = ctx(ownerA);
    for (const e of (await getDocs(collection(db, 'tenants', 'AAAAAA', 'events'))).docs) await assertSucceeds(deleteDoc(e.ref));
    await assertSucceeds(deleteDoc(doc(db, 'tenants', 'AAAAAA', 'state', 'main')));
    await assertSucceeds(deleteDoc(doc(db, 'tenants', 'AAAAAA')));
    await assertSucceeds(deleteDoc(doc(db, 'owners', 'ownerA')));
  });
});
