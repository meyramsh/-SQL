CREATE DATABASE Customers_transactions;

UPDATE customers SET Gender = NULL WHERE Gender = '';
UPDATE customers SET Age = NULL WHERE Age = '';
ALTER TABLE Customers MODIFY AGE INT NULL;

SELECT * FROM Customers;

CREATE TABLE Transactions
(date_new DATE,
Id_check INT,
ID_client INT,
Count_products DECIMAL(10,3), 
Sum_payment DECIMAL(10,2));

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\transactions_finaly.csv"
INTO TABLE Transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;


show variables like 'secure_file_priv';

SELECT * FROM Transactions;

# 1. список клиентов с непрерывной историей за год, то есть каждый месяц на регулярной основе без пропусков за указанный годовой период, 
# средний чек за период с 01.06.2015 по 01.06.2016, средняя сумма покупок за месяц, количество всех операций по клиенту за период;

WITH monthly_activity AS (
    SELECT
        ID_client,
        date_new
    FROM Transactions
    WHERE date_new >= '2015-06-01'
      AND date_new < '2016-06-01'
    GROUP BY ID_client, date_new
),
active_clients AS (
    SELECT
        ID_client
    FROM monthly_activity
    GROUP BY ID_client
    HAVING COUNT(*) = 12
)
SELECT
    t.ID_client,
    ROUND(SUM(t.Sum_payment) / COUNT(DISTINCT t.Id_check), 2) AS avg_check,
    ROUND(SUM(t.Sum_payment) / 12, 2) AS avg_month_amount,
    COUNT(DISTINCT t.Id_check) AS operations_cnt
FROM Transactions t
JOIN active_clients a
    ON t.ID_client = a.ID_client
WHERE t.date_new >= '2015-06-01'
  AND t.date_new < '2016-06-01'
GROUP BY t.ID_client
ORDER BY avg_month_amount DESC;

# информацию в разрезе месяцев:
# 2 a) Средняя сумма чека по месяцам

WITH checks AS (
    SELECT
        MONTH(date_new) AS month_dt,
        Id_check,
        SUM(Sum_payment) AS check_amount
    FROM Transactions
    GROUP BY MONTH(date_new), Id_check
)
SELECT
    month_dt,
    ROUND(AVG(check_amount),2) AS avg_check
FROM checks
GROUP BY month_dt
ORDER BY month_dt;

# 2 b) Количество операций по месяцам

SELECT
     MONTH(date_new) AS month_dt,
    COUNT(DISTINCT Id_check) AS operations_cnt
FROM Transactions
GROUP BY month_dt
ORDER BY month_dt;

# 2 c) Количество клиентов по месяцам

SELECT
    MONTH(date_new) AS month_dt,
    COUNT(DISTINCT ID_client) AS clients_cnt
FROM Transactions
GROUP BY month_dt
ORDER BY month_dt;

# 2 d) долю от общего количества операций за год и долю в месяц от общей суммы операций

WITH monthly AS (
    SELECT
        MONTH(date_new) AS month_dt,
        COUNT(DISTINCT Id_check) AS operations,
        SUM(Sum_payment) AS amount_sum
    FROM Transactions
    GROUP BY MONTH(date_new)
)
SELECT
    month_dt,
    operations,
    amount_sum,

    ROUND(
        operations /
        SUM(operations) OVER(),
        2
    ) AS operation_share,

    ROUND(
        amount_sum /
        SUM(amount_sum) OVER(),
        2
    ) AS revenue_share

FROM monthly
ORDER BY month_dt;

# 2 e) вывести % соотношение M/F/NA в каждом месяце с их долей затрат

SELECT
     MONTH(t.date_new),
    COALESCE(c.Gender,'NULL') AS gender,

    COUNT(DISTINCT t.ID_client) AS clients_cnt,

    ROUND(
        COUNT(DISTINCT t.ID_client) * 100.0 /
        SUM(COUNT(DISTINCT t.ID_client))
        OVER (PARTITION BY MONTH(t.date_new)),
        2
    ) AS gender_pct,

    SUM(t.Sum_payment) AS amount_sum,

    ROUND(
        SUM(t.Sum_payment) * 100.0 /
        SUM(SUM(t.Sum_payment))
        OVER (PARTITION BY MONTH(t.date_new)),
        2
    ) AS spend_pct

FROM Transactions t
JOIN Customers c
    ON t.ID_client = c.Id_client

GROUP BY
    MONTH(t.date_new),
    COALESCE(c.Gender,'NULL');

# 3. возрастные группы клиентов с шагом 10 лет и отдельно клиентов, у которых нет данной информации, 
# с параметрами сумма и количество операций за весь период, и поквартально - средние показатели и %.

SELECT
    QUARTER(t.date_new) AS quarter_dt,
    
    CASE
        WHEN Age IS NULL THEN 'NULL'
        WHEN Age >= 100 THEN '100+'
        ELSE CONCAT(
            FLOOR(Age/10)*10,
            '-',
            FLOOR(Age/10)*10 + 9
        )
    END AS age_group,

    COUNT(DISTINCT t.Id_check) AS operations_cnt,
    ROUND(AVG(t.Sum_payment),2) AS avg_payment,
    SUM(t.Sum_payment) AS amount_sum,
    
     ROUND(
        SUM(t.Sum_payment) * 100.0 /
        SUM(SUM(t.Sum_payment))
        OVER (
            PARTITION BY QUARTER(t.date_new)
        ),
        2
    ) AS amount_share_pct
       

FROM Transactions t
LEFT JOIN Customers c
    ON t.ID_client = c.Id_client

GROUP BY
    QUARTER(t.date_new),
    age_group
ORDER BY QUARTER(t.date_new), age_group;

