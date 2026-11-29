const test = require('node:test');
const assert = require('node:assert/strict');
const supertest = require('supertest');
const app = require('../index');

const request = supertest(app);

test('GET /health returns status ok', async () => {
  const res = await request.get('/health');
  assert.equal(res.status, 200);
  assert.equal(res.body.status, 'ok');
});

test('POST /api/auth/login with valid employee PIN returns JWT token and user info', async () => {
  const res = await request
    .post('/api/auth/login')
    .send({ employee_code: 'S101', pin: '1234' });

  assert.equal(res.status, 200);
  assert.ok(res.body.token);
  assert.equal(res.body.user.employee_code, 'S101');
  assert.equal(res.body.user.role, 'waiter');
});

test('GET /api/categories returns category list', async () => {
  const res = await request.get('/api/categories');
  assert.equal(res.status, 200);
  assert.ok(Array.isArray(res.body));
  assert.ok(res.body.length > 0);
});

test('GET /api/menu returns menu item list', async () => {
  const res = await request.get('/api/menu');
  assert.equal(res.status, 200);
  assert.ok(Array.isArray(res.body));
  assert.ok(res.body.length > 0);
});

test('POST /api/orders without auth token fails with 401', async () => {
  const res = await request
    .post('/api/orders')
    .send({
      type: 'dine_in',
      items: [{ menu_item_id: 1, quantity: 1, unit_price: 1450 }]
    });

  assert.equal(res.status, 401);
});

test('Full Order Lifecycle: Login, Place Order, Kitchen Update, Pay Order', async () => {
  // 1. Login as Server
  const loginRes = await request
    .post('/api/auth/login')
    .send({ employee_code: 'S101', pin: '1234' });
  const serverToken = loginRes.body.token;

  // 2. Place Order
  const orderRes = await request
    .post('/api/orders')
    .set('Authorization', `Bearer ${serverToken}`)
    .send({
      type: 'dine_in',
      tableId: 1,
      serverId: 4,
      items: [
        { menu_item_id: 1, quantity: 1, unit_price: 1450, note: 'No spicy' }
      ]
    });

  assert.equal(orderRes.status, 201);
  const orderId = orderRes.body.id;
  assert.ok(orderId);

  // 3. Login as Kitchen and update status
  const kitchenLoginRes = await request
    .post('/api/auth/login')
    .send({ employee_code: 'K101', pin: '1234' });
  const kitchenToken = kitchenLoginRes.body.token;

  const kitchenRes = await request
    .put(`/api/orders/${orderId}/kitchen-status`)
    .set('Authorization', `Bearer ${kitchenToken}`)
    .send({ status: 'ready' });

  assert.equal(kitchenRes.status, 200);

  // 4. Pay Order as Cashier
  const cashierLoginRes = await request
    .post('/api/auth/login')
    .send({ employee_code: 'C101', pin: '1234' });
  const cashierToken = cashierLoginRes.body.token;

  const payRes = await request
    .post(`/api/orders/${orderId}/pay`)
    .set('Authorization', `Bearer ${cashierToken}`)
    .send({
      payment_method_id: 1,
      amount_received: 3000,
      discount: 0
    });

  assert.equal(payRes.status, 200);
  assert.equal(payRes.body.order.status, 'paid');
});
