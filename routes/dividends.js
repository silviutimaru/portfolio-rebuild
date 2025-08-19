const express = require('express');
const router = express.Router();
const { authenticate } = require('../middleware/auth');

// Get dividend payments
router.get('/payments', authenticate, async (req, res) => {
  const { pool } = require('../server');
  try {
    const result = await pool.query(
      'SELECT * FROM dividend_payments WHERE user_id = $1 ORDER BY payment_date DESC',
      [req.userId]
    );
    res.json(result.rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Add dividend payment
router.post('/payments', authenticate, async (req, res) => {
  const { pool } = require('../server');
  const { 
    symbol, company_name, platform, shares_owned, 
    dividend_per_share, ex_dividend_date, payment_date 
  } = req.body;
  
  try {
    const total_amount = shares_owned * dividend_per_share;
    const result = await pool.query(
      `INSERT INTO dividend_payments 
       (user_id, symbol, company_name, platform, shares_owned, dividend_per_share, 
        total_amount, ex_dividend_date, payment_date)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9) 
       ON CONFLICT (user_id, symbol, ex_dividend_date, platform) 
       DO UPDATE SET 
         shares_owned = $5, 
         dividend_per_share = $6, 
         total_amount = $7
       RETURNING *`,
      [req.userId, symbol, company_name, platform, shares_owned, 
       dividend_per_share, total_amount, ex_dividend_date, payment_date]
    );
    res.json(result.rows[0]);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get dividend calendar
router.get('/calendar', authenticate, async (req, res) => {
  const { pool } = require('../server');
  try {
    // Get user's holdings
    const holdings = await pool.query(`
      SELECT DISTINCT symbol 
      FROM portfolio_transactions 
      WHERE user_id = $1
    `, [req.userId]);
    
    const symbols = holdings.rows.map(h => h.symbol);
    
    if (symbols.length === 0) {
      return res.json([]);
    }
    
    // Get dividend calendar for user's holdings
    const result = await pool.query(
      'SELECT * FROM dividend_calendar WHERE symbol = ANY($1) AND payment_date >= CURRENT_DATE ORDER BY payment_date',
      [symbols]
    );
    res.json(result.rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

module.exports = router;
