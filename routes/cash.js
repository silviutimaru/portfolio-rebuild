const express = require('express');
const router = express.Router();
const { authenticate } = require('../middleware/auth');

// Get cash transactions
router.get('/transactions', authenticate, async (req, res) => {
  const { pool } = require('../server');
  try {
    const result = await pool.query(
      'SELECT * FROM cash_transactions WHERE user_id = $1 ORDER BY transaction_date DESC',
      [req.userId]
    );
    res.json(result.rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Add cash transaction
router.post('/transactions', authenticate, async (req, res) => {
  const { pool } = require('../server');
  const { transaction_type, amount, platform, description, transaction_date } = req.body;
  
  try {
    const result = await pool.query(
      `INSERT INTO cash_transactions 
       (user_id, transaction_type, amount, platform, description, transaction_date)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
      [req.userId, transaction_type, amount, platform, description, transaction_date]
    );
    
    // Update cash balance
    await pool.query(
      `INSERT INTO cash_balances (user_id, platform, balance)
       VALUES ($1, $2, (SELECT calculate_cash_balance($1, $2)))
       ON CONFLICT (user_id, platform)
       DO UPDATE SET balance = (SELECT calculate_cash_balance($1, $2)), last_updated = NOW()`,
      [req.userId, platform]
    );
    
    res.json(result.rows[0]);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get cash balance by platform
router.get('/balance/:platform', authenticate, async (req, res) => {
  const { pool } = require('../server');
  try {
    const result = await pool.query(
      'SELECT balance FROM cash_balances WHERE user_id = $1 AND platform = $2',
      [req.userId, req.params.platform]
    );
    
    if (result.rows.length === 0) {
      // Calculate and store if not exists
      const calcResult = await pool.query(
        'SELECT calculate_cash_balance($1, $2) as balance',
        [req.userId, req.params.platform]
      );
      res.json({ balance: calcResult.rows[0].balance || 0 });
    } else {
      res.json({ balance: result.rows[0].balance });
    }
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

module.exports = router;
