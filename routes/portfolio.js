const express = require('express');
const router = express.Router();
const { authenticate } = require('../middleware/auth');

// Get all transactions
router.get('/transactions', authenticate, async (req, res) => {
  const { pool } = require('../server');
  try {
    const result = await pool.query(
      'SELECT * FROM portfolio_transactions WHERE user_id = $1 ORDER BY transaction_date DESC',
      [req.userId]
    );
    res.json(result.rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Add transaction
router.post('/transactions', authenticate, async (req, res) => {
  const { pool } = require('../server');
  const { symbol, company_name, transaction_type, quantity, price, platform, transaction_date, notes } = req.body;
  
  try {
    const total = quantity * price;
    const result = await pool.query(
      `INSERT INTO portfolio_transactions 
       (user_id, symbol, company_name, transaction_type, quantity, price, total, platform, transaction_date, notes)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) RETURNING *`,
      [req.userId, symbol, company_name, transaction_type, quantity, price, total, platform, transaction_date, notes]
    );
    res.json(result.rows[0]);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get holdings summary
router.get('/holdings', authenticate, async (req, res) => {
  const { pool } = require('../server');
  try {
    const result = await pool.query(`
      SELECT 
        symbol,
        company_name,
        SUM(CASE WHEN transaction_type = 'buy' THEN quantity ELSE -quantity END) as total_shares,
        AVG(CASE WHEN transaction_type = 'buy' THEN price ELSE NULL END) as avg_buy_price,
        MAX(transaction_date) as last_transaction_date
      FROM portfolio_transactions
      WHERE user_id = $1
      GROUP BY symbol, company_name
      HAVING SUM(CASE WHEN transaction_type = 'buy' THEN quantity ELSE -quantity END) > 0
    `, [req.userId]);
    res.json(result.rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

module.exports = router;
