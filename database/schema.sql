-- Users table (core authentication)
CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    username VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    totp_secret VARCHAR(255),
    biometric_enabled BOOLEAN DEFAULT false,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Portfolio transactions table
CREATE TABLE IF NOT EXISTS portfolio_transactions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    symbol VARCHAR(10) NOT NULL,
    company_name VARCHAR(255),
    transaction_type VARCHAR(10) NOT NULL CHECK (transaction_type IN ('buy', 'sell')),
    quantity DECIMAL(20, 8) NOT NULL,
    price DECIMAL(20, 8) NOT NULL,
    total DECIMAL(20, 2) NOT NULL,
    platform VARCHAR(50) NOT NULL,
    transaction_date DATE NOT NULL,
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Cash transactions table
CREATE TABLE IF NOT EXISTS cash_transactions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    transaction_type VARCHAR(20) NOT NULL CHECK (transaction_type IN ('deposit', 'withdrawal')),
    amount DECIMAL(15, 2) NOT NULL,
    platform VARCHAR(50) NOT NULL,
    description TEXT,
    transaction_date DATE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Cash balances table
CREATE TABLE IF NOT EXISTS cash_balances (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    platform VARCHAR(50) NOT NULL,
    balance DECIMAL(15, 2) NOT NULL DEFAULT 0,
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id, platform)
);

-- Platform fees table
CREATE TABLE IF NOT EXISTS platform_fees (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    platform VARCHAR(50) NOT NULL,
    amount DECIMAL(10, 2) NOT NULL,
    fee_type VARCHAR(50),
    description TEXT,
    transaction_date DATE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Watchlist table
CREATE TABLE IF NOT EXISTS watchlist (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    symbol VARCHAR(10) NOT NULL,
    company_name VARCHAR(255),
    added_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    notes TEXT,
    UNIQUE(user_id, symbol)
);

-- Blog posts table
CREATE TABLE IF NOT EXISTS blog_posts (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    title VARCHAR(500) NOT NULL,
    slug VARCHAR(500) UNIQUE NOT NULL,
    content TEXT NOT NULL,
    excerpt TEXT,
    published BOOLEAN DEFAULT false,
    views INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Analytics events table
CREATE TABLE IF NOT EXISTS analytics_events (
    id SERIAL PRIMARY KEY,
    user_id INTEGER,
    event_type VARCHAR(100) NOT NULL,
    event_data JSONB,
    ip_address VARCHAR(45),
    user_agent TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Dividend tables (from your migration file)
CREATE TABLE IF NOT EXISTS dividend_calendar (
    id SERIAL PRIMARY KEY,
    symbol VARCHAR(10) NOT NULL,
    company_name VARCHAR(255),
    ex_dividend_date DATE NOT NULL,
    record_date DATE,
    payment_date DATE,
    declaration_date DATE,
    dividend_amount DECIMAL(10, 4) NOT NULL,
    dividend_type VARCHAR(50) DEFAULT 'cash',
    frequency VARCHAR(50),
    currency VARCHAR(10) DEFAULT 'USD',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(symbol, ex_dividend_date)
);

CREATE TABLE IF NOT EXISTS dividend_payments (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    symbol VARCHAR(10) NOT NULL,
    company_name VARCHAR(255),
    platform VARCHAR(50) NOT NULL,
    shares_owned DECIMAL(20, 8) NOT NULL,
    dividend_per_share DECIMAL(10, 4) NOT NULL,
    total_amount DECIMAL(15, 2) NOT NULL,
    ex_dividend_date DATE NOT NULL,
    record_date DATE,
    payment_date DATE NOT NULL,
    dividend_type VARCHAR(50) DEFAULT 'cash',
    currency VARCHAR(10) DEFAULT 'USD',
    status VARCHAR(50) DEFAULT 'pending',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id, symbol, ex_dividend_date, platform)
);

CREATE TABLE IF NOT EXISTS dividend_income (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    symbol VARCHAR(10) NOT NULL,
    amount DECIMAL(15, 2) NOT NULL,
    payment_date DATE NOT NULL,
    platform VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS dividend_api_cache (
    id SERIAL PRIMARY KEY,
    symbol VARCHAR(10) NOT NULL,
    api_endpoint VARCHAR(255) NOT NULL,
    response_data JSONB NOT NULL,
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(symbol, api_endpoint)
);

-- Create all indexes
CREATE INDEX idx_portfolio_user ON portfolio_transactions(user_id);
CREATE INDEX idx_portfolio_symbol ON portfolio_transactions(symbol);
CREATE INDEX idx_cash_user ON cash_transactions(user_id);
CREATE INDEX idx_dividend_calendar_symbol ON dividend_calendar(symbol);
CREATE INDEX idx_dividend_payments_user ON dividend_payments(user_id);

-- Create the calculate_cash_balance function
CREATE OR REPLACE FUNCTION calculate_cash_balance(p_user_id INTEGER, p_platform VARCHAR)
RETURNS DECIMAL AS $$
DECLARE
    v_balance DECIMAL := 0;
BEGIN
    SELECT COALESCE(SUM(
        CASE 
            WHEN transaction_type = 'deposit' THEN amount
            WHEN transaction_type = 'withdrawal' THEN -amount
        END
    ), 0) INTO v_balance
    FROM cash_transactions
    WHERE user_id = p_user_id AND platform = p_platform;
    
    SELECT v_balance + COALESCE(SUM(
        CASE 
            WHEN transaction_type = 'buy' THEN -total
            WHEN transaction_type = 'sell' THEN total
        END
    ), 0) INTO v_balance
    FROM portfolio_transactions
    WHERE user_id = p_user_id AND platform = p_platform;
    
    SELECT v_balance - COALESCE(SUM(amount), 0) INTO v_balance
    FROM platform_fees
    WHERE user_id = p_user_id AND platform = p_platform;
    
    SELECT v_balance + COALESCE(SUM(total_amount), 0) INTO v_balance
    FROM dividend_payments
    WHERE user_id = p_user_id AND platform = p_platform;
    
    RETURN v_balance;
END;
$$ LANGUAGE plpgsql;
