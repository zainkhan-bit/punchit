const express = require('express');
const cors = require('cors');
require('dotenv').config();

const apiRoutes = require('./src/routes/api');
const { errorHandler } = require('./src/middleware/error');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(cors());
app.use(express.json());

// Health check endpoint
app.get('/health', (req, res) => {
  res.json({ status: 'ok', service: 'PunchIt Fusion SaaS Backend', timestamp: new Date().toISOString() });
});

// Mount API routes
app.use('/api', apiRoutes);

// Error Handling Middleware
app.use(errorHandler);

if (process.env.NODE_ENV !== 'test') {
  app.listen(PORT, () => {
    console.log(`PunchIt Fusion SaaS Backend server running on port ${PORT}`);
  });
}

module.exports = app;
