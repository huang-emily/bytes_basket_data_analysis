-- 1) What were the order counts, sales, and AOV for Macbooks sold in North America for each quarter across all years? 
    -- JOIN orders to customers and geo_lookup to filter for North America. 
    -- Use the DATE_TRUNC function to group by quarter.

SELECT
  DATE_TRUNC(orders.purchase_ts, QUARTER) AS purchase_quarter,
  COUNT(DISTINCT orders.id) AS order_count,
  ROUND(SUM(usd_price), 2) AS total_sales,
  ROUND(AVG(usd_price), 2) AS aov
FROM
  `core.orders` AS orders
LEFT JOIN `core.customers` AS customers 
  ON orders.customer_id = customers.id
LEFT JOIN `core.geo_lookup` AS geo 
  ON geo.country_code = customers.country_code
WHERE
  LOWER(orders.product_name) LIKE '%macbook%'
  AND geo.region = 'NA'
GROUP BY 1
ORDER BY 1 DESC;


-- 1b) What is the average quarterly order count and total sales for Macbooks sold in North America?
    -- Create a CTE using orders, customers, and geo table to calculate the quarterly metrics
    -- Calculate the AVG(order count) and AVG(total sales) from that CTE.

WITH quaterly_metrics AS 
(
  SELECT
    DATE_TRUNC(orders.purchase_ts, QUARTER) AS purchase_quarter,
    COUNT(DISTINCT orders.id) AS order_count,
    SUM(usd_price) AS total_sales
  FROM
    `core.orders` AS orders
  LEFT JOIN `core.customers` AS customers 
    ON orders.customer_id = customers.id
  LEFT JOIN `core.geo_lookup` AS geo 
    ON geo.country_code = customers.country_code
  WHERE
    LOWER(orders.product_name) LIKE '%macbook%'
    AND geo.region = 'NA'
  GROUP BY 1
)
SELECT
  ROUND(AVG(order_count), 2) AS avg_order_count,
  ROUND(AVG(total_sales), 2) AS avg_total_sales
FROM
  quaterly_metrics;


-- 2) For products purchased in 2022 on the website or products purchased on mobile in any year, which region has the average highest time to deliver? 
    -- JOIN orders to order_status to calculate the time difference between purchase_ts and delivery_ts.
    -- JOIN orders to customers and geo_lookup to get the region.
    -- FILTER for the purchase year and platform, and exclude null regions.
    -- Use the DATE_DIFF function to calculate the time difference in days
        -- the AVG function to calculate the average time to deliver for each region.

SELECT 
  geo.region,
  ROUND(AVG(DATE_DIFF(status.delivery_ts, status.purchase_ts, DAY)), 2) AS average_time_to_deliver
FROM 
  `core.orders` AS orders
LEFT JOIN `core.order_status` AS status
  ON status.order_id = orders.id
LEFT JOIN `core.customers` AS customers 
  ON orders.customer_id = customers.id
LEFT JOIN `core.geo_lookup` AS geo 
  ON geo.country_code = customers.country_code
WHERE
  region != 'null'
  AND
  (
    (EXTRACT(YEAR from orders.purchase_ts) = 2022
    AND purchase_platform = 'website')
    OR
    purchase_platform = 'mobile app'
  )
GROUP BY 1
ORDER BY 2 DESC;

-- 2b) What about website purchases made in 2022 or Samsung purchases made in 2021, expressing time to deliver in weeks instead of days?
    -- JOIN orders to order_status to calculate the time difference between purchase_ts and delivery_ts.
    -- JOIN orders to customers and geo_lookup to get the region.
    -- FILTER for the purchase year, platform, and product_name, and exclude null regions.
    -- Use the EXTRACT function to get the purchase year, 
        -- the DATE_DIFF function to calculate the time difference in weeks, 
        -- the AVG function to calculate the average time to deliver for each region.

SELECT 
  EXTRACT(YEAR FROM status.purchase_ts) AS purchase_year,
  geo.region,
  ROUND(AVG(DATE_DIFF(status.delivery_ts, status.purchase_ts, WEEK)), 2) AS average_time_to_deliver
FROM 
  `core.orders` AS orders
LEFT JOIN `core.order_status` AS status
  ON status.order_id = orders.id
LEFT JOIN `core.customers` AS customers 
  ON orders.customer_id = customers.id
LEFT JOIN `core.geo_lookup` AS geo 
  ON geo.country_code = customers.country_code
WHERE
  region != 'null'
  AND
  (
    (
      EXTRACT(YEAR from orders.purchase_ts) = 2022
      AND purchase_platform = 'website'
    )
    OR
    (
      LOWER(product_name) LIKE '%samsung%'
      AND EXTRACT(YEAR from orders.purchase_ts) = 2021
    )
  )
GROUP BY 1, 2
ORDER BY 1, 3 DESC;


-- 3) What was the refund rate and refund count for each product overall? 
    -- JOIN orders to order_status to determine if a product was refunded or not.
    - Use the IF function to create a binary variable for refunded products, 
        -- the SUM function to calculate the total number of refunded products, 
        -- the AVG function to calculate the refund rate for each product.
SELECT
  CASE 
    WHEN orders.product_name = '27in"" 4k gaming monitor' THEN '27in 4k Gaming Monitor'
    ELSE INITCAP(orders.product_name)
  END AS product_name,
  ROUND(SUM(IF(status.refund_ts IS NULL, 0, 1)), 4) AS refund_count,
  ROUND(AVG(IF(status.refund_ts IS NULL, 0, 1)), 4) AS refund_rate
FROM
  `core.orders` AS orders
LEFT JOIN `core.order_status` AS status
  ON status.order_id = orders.id
GROUP BY 1
ORDER BY 3 DESC;



-- 4) Within each region, what is the most popular product?
    -- Create a CTE using orders, customers, and geo table to calculate the order count for each product within each region.
    -- Use the RANK function to rank the products within each region based on order count, and filter for the top-ranked product in each region.
WITH region_order_count AS (
  SELECT 
    CASE 
      WHEN orders.product_name = '27in"" 4k gaming monitor' THEN '27in 4k Gaming Monitor'
      ELSE INITCAP(orders.product_name)
    END AS product_name,
    geo.region,
    COUNT(DISTINCT orders.id) AS order_count
  FROM 
    `core.orders` AS orders
  LEFT JOIN `core.order_status` AS status
    ON status.order_id = orders.id
  LEFT JOIN `core.customers` AS customers 
    ON orders.customer_id = customers.id
  LEFT JOIN `core.geo_lookup` AS geo 
    ON geo.country_code = customers.country_code
  GROUP BY 1, 2
  ORDER BY 3 DESC
)
SELECT
  product_name,
  region,
  order_count
FROM
  region_order_count
WHERE
  region != 'null'
QUALIFY RANK() OVER (PARTITION BY region ORDER BY order_count DESC) = 1
ORDER BY order_count DESC;


-- 5) How does the time to make a purchase differ between loyalty customers vs. non-loyalty customers? 
    -- JOIN orders to order_status to calculate the time difference between purchase_ts and created_on.
    -- JOIN orders to customers to get the loyalty_program status.
    -- Use the CASE function to create a binary variable for loyalty vs. non-loyalty customers, 
        -- the AVG function to calculate the average time to make a purchase for each group.
SELECT
  CASE
    WHEN customers.loyalty_program = 0 THEN 'non-loyalty'
    ELSE 'loyalty'
  END AS loyalty_status,
  ROUND(AVG(DATE_DIFF(status.purchase_ts, customers.created_on, DAY)), 2) AS purchase_diff_day,
  ROUND(AVG(DATE_DIFF(status.purchase_ts, customers.created_on, MONTH)), 2) AS purchase_diff_month
FROM 
  `core.orders` AS orders
LEFT JOIN `core.order_status` AS status
  ON status.order_id = orders.id
LEFT JOIN `core.customers` AS customers 
  ON orders.customer_id = customers.id
GROUP BY 1;

-- 5b) What about purchase per loyalty program, per purchase platform? Return the number of records to benchmark the severity of nulls.
    -- JOIN orders to order_status to calculate the time difference between purchase_ts and created_on.
    -- JOIN orders to customers to get the loyalty_program status.
    -- Use the CASE function to create a binary variable for loyalty vs. non-loyalty customers, 
        -- the AVG function to calculate the average time to make a purchase for each group
SELECT
  CASE
    WHEN customers.loyalty_program = 0 THEN 'non-loyalty'
    ELSE 'loyalty'
  END AS loyalty_status,
  orders.purchase_platform,
  ROUND(AVG(DATE_DIFF(status.purchase_ts, customers.created_on, DAY)), 2) AS purchase_diff_day,
  ROUND(AVG(DATE_DIFF(status.purchase_ts, customers.created_on, MONTH)), 2) AS purchase_diff_month
FROM 
  `core.orders` AS orders
LEFT JOIN `core.order_status` AS status
  ON status.order_id = orders.id
LEFT JOIN `core.customers` AS customers 
  ON orders.customer_id = customers.id
GROUP BY 1, 2
ORDER BY 1, 2;

