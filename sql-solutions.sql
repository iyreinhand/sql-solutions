-- ============================================================================
-- File: sql-solutions.sql
-- Author: Arunima Kushwaha
-- Description: Structured SQL relational schema, sample dataset, and analytical
--              queries demonstrating JOINs, Aggregations, Subqueries, CTEs,
--              and Window Functions (PostgreSQL / MySQL 8.0+ compatible).
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. SCHEMA DEFINITION (DDL)
-- ----------------------------------------------------------------------------

DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS customers;

CREATE TABLE customers (
    customer_id INT PRIMARY KEY,
    full_name   VARCHAR(100) NOT NULL,
    email       VARCHAR(120) UNIQUE NOT NULL,
    city        VARCHAR(60)  NOT NULL,
    signup_date DATE         NOT NULL
);

CREATE TABLE products (
    product_id   INT PRIMARY KEY,
    product_name VARCHAR(100)  NOT NULL,
    category     VARCHAR(50)   NOT NULL,
    unit_price   DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0)
);

CREATE TABLE orders (
    order_id    INT PRIMARY KEY,
    customer_id INT         NOT NULL,
    order_date  DATE        NOT NULL,
    status      VARCHAR(20) NOT NULL CHECK (status IN ('Completed', 'Pending', 'Cancelled')),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

CREATE TABLE order_items (
    order_item_id INT PRIMARY KEY,
    order_id      INT           NOT NULL,
    product_id    INT           NOT NULL,
    quantity      INT           NOT NULL CHECK (quantity > 0),
    discount_pct  DECIMAL(5,2)  DEFAULT 0.00,
    FOREIGN KEY (order_id) REFERENCES orders(order_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- ----------------------------------------------------------------------------
-- 2. SAMPLE DATA INSERTION (DML)
-- ----------------------------------------------------------------------------

INSERT INTO customers (customer_id, full_name, email, city, signup_date) VALUES
(1, 'Aarav Sharma',   'aarav.sharma@example.com',   'Bhopal',    '2025-01-12'),
(2, 'Priya Verma',    'priya.verma@example.com',    'Indore',    '2025-02-05'),
(3, 'Rohan Nair',     'rohan.nair@example.com',     'Pune',      '2025-03-19'),
(4, 'Ananya Gupta',   'ananya.gupta@example.com',   'Bhopal',    '2025-04-22'),
(5, 'Vikram Joshi',   'vikram.joshi@example.com',   'Bengaluru', '2025-05-10');

INSERT INTO products (product_id, product_name, category, unit_price) VALUES
(101, 'Mechanical Keyboard', 'Electronics', 4500.00),
(102, 'Wireless Mouse',      'Electronics', 1200.00),
(103, 'USB-C Hub',           'Accessories', 1800.00),
(104, 'Laptop Stand',        'Accessories', 1500.00),
(105, '27-Inch Monitor',     'Electronics', 18500.00);

INSERT INTO orders (order_id, customer_id, order_date, status) VALUES
(1001, 1, '2026-01-10', 'Completed'),
(1002, 2, '2026-01-14', 'Completed'),
(1003, 1, '2026-02-02', 'Completed'),
(1004, 3, '2026-02-18', 'Cancelled'),
(1005, 4, '2026-03-05', 'Completed'),
(1006, 2, '2026-03-12', 'Completed');

INSERT INTO order_items (order_item_id, order_id, product_id, quantity, discount_pct) VALUES
(1, 1001, 101, 1, 10.00),
(2, 1001, 102, 2,  0.00),
(3, 1002, 105, 1,  5.00),
(4, 1003, 103, 1,  0.00),
(5, 1003, 104, 1,  5.00),
(6, 1004, 101, 1,  0.00),
(7, 1005, 102, 3, 10.00),
(8, 1006, 103, 2,  0.00);

-- ----------------------------------------------------------------------------
-- 3. JOINS (INNER JOIN & LEFT JOIN)
-- ----------------------------------------------------------------------------

-- Q1: Retrieve all completed order line items with customer details and net line total.
SELECT
    o.order_id,
    o.order_date,
    c.full_name AS customer_name,
    c.city,
    p.product_name,
    oi.quantity,
    ROUND(oi.quantity * p.unit_price * (1 - oi.discount_pct / 100.0), 2) AS net_amount
FROM orders o
INNER JOIN customers c   ON o.customer_id = c.customer_id
INNER JOIN order_items oi ON o.order_id = oi.order_id
INNER JOIN products p    ON oi.product_id = p.product_id
WHERE o.status = 'Completed'
ORDER BY o.order_date ASC;

-- Q2: Identify customers who have never placed a completed order (LEFT JOIN + NULL check).
SELECT
    c.customer_id,
    c.full_name,
    c.city
FROM customers c
LEFT JOIN orders o
    ON c.customer_id = o.customer_id
    AND o.status = 'Completed'
WHERE o.order_id IS NULL;

-- ----------------------------------------------------------------------------
-- 4. AGGREGATIONS (GROUP BY & HAVING)
-- ----------------------------------------------------------------------------

-- Q3: Calculate total revenue and units sold per category for completed orders,
--     filtering for categories generating more than 5,000 in revenue.
SELECT
    p.category,
    COUNT(DISTINCT o.order_id) AS total_orders,
    SUM(oi.quantity) AS total_units_sold,
    ROUND(SUM(oi.quantity * p.unit_price * (1 - oi.discount_pct / 100.0)), 2) AS total_revenue
FROM order_items oi
INNER JOIN orders o   ON oi.order_id = o.order_id
INNER JOIN products p ON oi.product_id = p.product_id
WHERE o.status = 'Completed'
GROUP BY p.category
HAVING SUM(oi.quantity * p.unit_price * (1 - oi.discount_pct / 100.0)) > 5000
ORDER BY total_revenue DESC;

-- ----------------------------------------------------------------------------
-- 5. SUBQUERIES (Scalar & Correlated Subqueries)
-- ----------------------------------------------------------------------------

-- Q4: Find products priced above the average unit price across all catalog items.
SELECT
    product_id,
    product_name,
    category,
    unit_price
FROM products
WHERE unit_price > (
    SELECT AVG(unit_price)
    FROM products
)
ORDER BY unit_price DESC;

-- Q5: Fetch each customer's most recent completed order date using a correlated subquery.
SELECT
    c.customer_id,
    c.full_name,
    (
        SELECT MAX(o.order_date)
        FROM orders o
        WHERE o.customer_id = c.customer_id
          AND o.status = 'Completed'
    ) AS last_completed_order
FROM customers c;

-- ----------------------------------------------------------------------------
-- 6. COMMON TABLE EXPRESSIONS (CTEs)
-- ----------------------------------------------------------------------------

-- Q6: Compute total spend per customer and classify them into loyalty tiers.
WITH customer_spend AS (
    SELECT
        c.customer_id,
        c.full_name,
        c.city,
        COALESCE(SUM(oi.quantity * p.unit_price * (1 - oi.discount_pct / 100.0)), 0) AS lifetime_spend
    FROM customers c
    LEFT JOIN orders o      ON c.customer_id = o.customer_id AND o.status = 'Completed'
    LEFT JOIN order_items oi ON o.order_id = oi.order_id
    LEFT JOIN products p    ON oi.product_id = p.product_id
    GROUP BY c.customer_id, c.full_name, c.city
)
SELECT
    customer_id,
    full_name,
    city,
    ROUND(lifetime_spend, 2) AS lifetime_spend,
    CASE
        WHEN lifetime_spend >= 10000 THEN 'Gold'
        WHEN lifetime_spend >= 3000  THEN 'Silver'
        ELSE 'Standard'
    END AS customer_tier
FROM customer_spend
ORDER BY lifetime_spend DESC;

-- ----------------------------------------------------------------------------
-- 7. WINDOW FUNCTIONS (DENSE_RANK, SUM OVER, LAG)
-- ----------------------------------------------------------------------------

-- Q7: Rank products by revenue within each category using DENSE_RANK().
WITH product_revenue AS (
    SELECT
        p.category,
        p.product_name,
        ROUND(SUM(oi.quantity * p.unit_price * (1 - oi.discount_pct / 100.0)), 2) AS revenue
    FROM order_items oi
    INNER JOIN orders o   ON oi.order_id = o.order_id
    INNER JOIN products p ON oi.product_id = p.product_id
    WHERE o.status = 'Completed'
    GROUP BY p.category, p.product_name
)
SELECT
    category,
    product_name,
    revenue,
    DENSE_RANK() OVER (PARTITION BY category ORDER BY revenue DESC) AS category_rank
FROM product_revenue;

-- Q8: Track running cumulative revenue and order-over-order spend difference per customer.
WITH order_totals AS (
    SELECT
        o.customer_id,
        c.full_name,
        o.order_id,
        o.order_date,
        ROUND(SUM(oi.quantity * p.unit_price * (1 - oi.discount_pct / 100.0)), 2) AS order_total
    FROM orders o
    INNER JOIN customers c   ON o.customer_id = c.customer_id
    INNER JOIN order_items oi ON o.order_id = oi.order_id
    INNER JOIN products p    ON oi.product_id = p.product_id
    WHERE o.status = 'Completed'
    GROUP BY o.customer_id, c.full_name, o.order_id, o.order_date
)
SELECT
    customer_id,
    full_name,
    order_id,
    order_date,
    order_total,
    SUM(order_total) OVER (
        PARTITION BY customer_id
        ORDER BY order_date, order_id
    ) AS running_customer_spend,
    order_total - LAG(order_total) OVER (
        PARTITION BY customer_id
        ORDER BY order_date, order_id
    ) AS diff_from_previous_order
FROM order_totals
ORDER BY customer_id, order_date;
