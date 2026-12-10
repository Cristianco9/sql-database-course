-- =============================================================================
-- Retail Sales and Inventory Management System
-- Views module
-- =============================================================================
-- A VIEW is a saved query. It stores no data of its own: every time you
-- SELECT it, PostgreSQL run the saved query on the current data.
-- A MATERIALIZED VIEW does store the result, so it is fast to read but must be
-- refreshed when the underlying data change.

-- =============================================================================
-- 1. BEGINNER
-- a readable product list: it replace supplier_id with the supplier name and
-- pulls the most useful values out the JSON "details" column.
-- =============================================================================

CREATE OR REPLACE VIEW v_product_catalog AS
SELECT
	p.id							AS product_id,
	p.sku,
	p.name							AS product_name,
	sp.name							AS supplier_name,
	p.details->>'color'				AS product_color,
	p.details->>'material'			AS product_material,
	p.details->>'country_of_origin'	AS country_of_origin
FROM product AS p
INNER JOIN supplier AS sp ON sp.id = p.supplier_id;

-- Use it like a normal table
SELECT * FROM v_product_catalog;

SELECT
	product_name,
	product_color,
	unit_price
FROM v_product_catalog
WHERE supplier_name = 'Adidas Colombia S.A.S'
	AND unit_price < 100
ORDER by unit_price, product_name DESC;

-- =============================================================================
-- 2. INTERMEDIATE 
-- Everything a manager needs to know about an employee in one place, without
-- repeating the same JOINS in every report.
-- =============================================================================

CREATE OR REPLACE VIEW v_employee_directory AS
SELECT
	e.id											AS employee_id,
	e.number										AS employee_number,
	u.first_name
		|| COALESCE(' ' || u.middle_name, ' ')
		|| ' ' || u.first_lastname
		|| COALESCE(' ' || u.second_lastname, ' ') 	AS full_name,
	u.email,
	r.name											AS role,
	st.store_number,
	st.name											AS store_name,
	c.name											AS city_name,
	d.name											AS department_name
FROM employee AS e
INNER JOIN "user" AS u 		ON u.id = e.user_data
INNER JOIN role AS r 		ON r.id = e.role
INNER JOIN store AS st 		ON st.id = e.store
INNER JOIN city AS c		ON c.id = st.city
INNER JOIN department AS d	ON d.id = c.department
ORDER BY employee_id ASC;

-- Use it like a normal table
SELECT * FROM v_employee_directory;

SELECT
	department_name,
	role,
	COUNT(*) AS employees
FROM v_employee_directory
GROUP BY department_name, role
ORDER BY department_name, role;

-- =============================================================================
-- 3. INTERMEDIATE 
-- One row per sale with who bought, who sold, where, how items and how
-- much money. The totals are calculated from sale_detail and product.
-- is_paid tells whether the sale has al least one Paid payment.
-- =============================================================================

CREATE OR REPLACE VIEW v_sale_summary AS
SELECT
	s.id											AS sale_id,
	s.date											AS sale_date,
	c.id											AS customer_id,
	cu_u.first_name || ' ' || cu_u.first_lastname	AS customer_data,
	em_u.first_name || ' ' || em_u.first_lastname	AS employee_data,
	st.name											AS store_name,
	COUNT(sd.id)									AS product_lines,
	SUM(sd.quantity)								AS units,
	SUM(sd.quantity * pr.unit_price)				AS gross_amount,
	SUM(sd.discount)								AS discount,
	SUM(sd.quantity * pr.unit_price - sd.discount)	AS net_amount,
	EXISTS (
		SELECT 1
		FROM payment AS p
		JOIN payment_status AS ps On ps.id = p.status
		WHERE p.sale_id = s.id AND ps.name = 'Paid'
	)												AS is_paid
FROM sale AS s
INNER JOIN customer AS c 		ON c.id = s.customer
INNER JOIN "user" AS cu_u		ON cu_u.id = c.user_data
INNER JOIN employee AS em		ON em.id = s.employee
INNER JOIN "user" AS em_u 		ON em_u.id = em.user_data
INNER JOIN store AS st			ON st.id = s.store
INNER JOIN sale_detail AS sd	ON sd.sale_detail = s.id
INNER JOIN product AS pr		ON pr.id = sd.product_id
GROUP BY sale_id, sale_date, customer_id, customer_data, employee_data,
		store_name, discount
ORDER BY sale_id;

-- Use it like a normal table
SELECT * FROM v_sale_summary;

SELECT
	customer_data,
	COUNT(*)  					AS purchases,
	ROUND(SUM(net_amount), 3) 	AS net_spent
FROM v_sale_summary
WHERE is_paid
GROUP BY customer_data
ORDER BY net_spent DESC
LIMIT 5;