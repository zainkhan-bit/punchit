let tenants = [
  { id: 1, name: 'PunchIt Premium Restaurant', slug: 'punchit-demo', status: 'active', plan: 'Enterprise Pro', branches: 2, staff: 8 },
  { id: 2, name: 'Tikka House & Grill', slug: 'tikka-house', status: 'active', plan: 'Pro', branches: 1, staff: 5 }
];

async function getTenants(req, res, next) {
  try {
    res.json(tenants);
  } catch (err) { next(err); }
}

async function registerTenant(req, res, next) {
  try {
    const { name, slug, plan = 'Pro' } = req.body;
    if (!name || !slug) {
      return res.status(400).json({ error: 'Restaurant Name aur Slug zaroori hain' });
    }
    const tenant = {
      id: Date.now(),
      name,
      slug,
      status: 'active',
      plan,
      branches: 1,
      staff: 1,
      created_at: new Date().toISOString()
    };
    tenants.push(tenant);
    res.status(201).json({ success: true, tenant });
  } catch (err) { next(err); }
}

async function toggleTenantStatus(req, res, next) {
  try {
    const id = parseInt(req.params.id);
    const tenant = tenants.find(t => t.id === id);
    if (!tenant) return res.status(404).json({ error: 'Tenant nahi mila' });
    tenant.status = tenant.status === 'active' ? 'suspended' : 'active';
    res.json({ success: true, tenant });
  } catch (err) { next(err); }
}

module.exports = {
  getTenants,
  registerTenant,
  toggleTenantStatus
};
