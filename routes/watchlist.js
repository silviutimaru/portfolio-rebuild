const express = require('express');
const router = express.Router();
const { authenticate } = require('../middleware/auth');

// Get watchlist
router.get('/', authenticate, async (req, res) => {
  const { pool } = require('../server');
  try {
    const result = await pool.query(
      'SELECT * FROM watchlist WHERE user_id = $1 ORDER BY added_at DESC',
      [req.userId]
    );
    res.json(result.rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Add to watchlist
router.post('/', authenticate, async (req, res) => {
  const { pool } = require('../server');
  const { symbol, company_name, notes } = req.body;
  
  try {
    const result = await pool.query(
      `INSERT INTO watchlist (user_id, symbol, company_name, notes)
       VALUES ($1, $2, $3, $4) 
       ON CONFLICT (user_id, symbol) DO UPDATE SET notes = $4
       RETURNING *`,
      [req.userId, symbol, company_name, notes]
    );
    res.json(result.rows[0]);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Remove from watchlist
router.delete('/:symbol', authenticate, async (req, res) => {
  const { pool } = require('../server');
  try {
    await pool.query(
      'DELETE FROM watchlist WHERE user_id = $1 AND symbol = $2',
      [req.userId, req.params.symbol]
    );
    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

module.exports = router;
