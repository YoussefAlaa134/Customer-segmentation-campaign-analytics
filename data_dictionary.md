# Data dictionary

`output/data/train_processed.csv` and `output/data/test_processed.csv` hold the modelling data:
**77,176 training orders and 19,294 test orders** (80/20 split, `random_state=42`), **68 columns**
each: 67 features plus the target `delivery_days`. The `*_scaled.csv` files carry the same 68
columns in the same order; the only difference is that the 15 numeric features are standardised
(mean 0, standard deviation 1) instead of in their original units.

Column names keep the transformer prefix from scikit-learn's `ColumnTransformer`:

| prefix | meaning | count |
| --- | --- | --- |
| `num__` | numeric feature, median-imputed | 15 |
| `cat__` | one-hot indicator for one category value, 0/1 | 52 |
| `delivery_days` | target | 1 |

How the columns are produced (see `notebooks/02_Data_Preprocessing.ipynb`):

1. Start from `output/data/orders_master_clean.csv` (built by `data_cleaned.py`).
2. Keep only orders with `order_status = 'delivered'` and a known `delivery_days`
   (96,470 of the 99,441 orders).
3. Derive the time features, then split 80/20.
4. Numeric columns: missing values filled with the training median, then `StandardScaler`
   in the scaled files only.
5. Categorical columns: missing values filled with the most frequent value, then
   `OneHotEncoder(handle_unknown='ignore', min_frequency=20)`. Each group below sums to
   exactly 1 per row, so the three dummy blocks are full one-hot encodings.

## Numeric features (15)

| Column | Type | Meaning | Raw Olist source |
| --- | --- | --- | --- |
| `num__customer_zip_code_prefix` | numeric | Customer ZIP code prefix, the first 5 digits of the Brazilian CEP (1003-99980 in the data) | `olist_customers_dataset.csv` → `customer_zip_code_prefix` |
| `num__n_items` | numeric | Number of item lines in the order (1-21, mean 1.14) | count of `olist_order_items_dataset.csv` rows per `order_id` |
| `num__items_value` | numeric | Sum of item prices in the order, R$ | sum of `olist_order_items_dataset.csv` → `price` per order |
| `num__freight` | numeric | Total freight charged on the order, R$ | sum of `olist_order_items_dataset.csv` → `freight_value` per order |
| `num__n_sellers` | numeric | Number of distinct sellers in the order (1-5) | count of distinct `seller_id` in `olist_order_items_dataset.csv` per order |
| `num__payment_value` | numeric | Total amount paid, R$ | sum of `olist_order_payments_dataset.csv` → `payment_value` per order, after dropping `not_defined` rows and zero-value rows that are not vouchers |
| `num__n_payments` | numeric | Number of payment records for the order (1-26) | count of `olist_order_payments_dataset.csv` rows per order |
| `num__max_installments` | numeric | Highest number of installments used (1 = paid in one go, up to 24) | max of `olist_order_payments_dataset.csv` → `payment_installments` per order |
| `num__used_voucher` | numeric, 0/1 | 1 when at least one payment record is a voucher, else 0 | `olist_order_payments_dataset.csv` → `payment_type` |
| `num__purch_dow` | numeric | Day of the week of the purchase, 0 = Monday … 6 = Sunday | `olist_orders_dataset.csv` → `order_purchase_timestamp` |
| `num__purch_hour` | numeric | Hour of the day of the purchase, 0-23 | `olist_orders_dataset.csv` → `order_purchase_timestamp` |
| `num__purch_m` | numeric | Month of the purchase, 1-12 | `olist_orders_dataset.csv` → `order_purchase_timestamp` |
| `num__purch_year` | numeric | Year of the purchase (2016-2018 in this data) | `olist_orders_dataset.csv` → `order_purchase_timestamp` |
| `num__est_days` | numeric | Days between the purchase and the estimated delivery date promised at checkout (3-156) | `order_estimated_delivery_date` minus the date part of `order_purchase_timestamp` |
| `num__approval_hours` | numeric | Hours between the purchase and the payment approval (0-738) | `order_approved_at` minus `order_purchase_timestamp` |

## Customer state indicators (27)

One column per Brazilian state of the customer. Source: `olist_customers_dataset.csv` → `customer_state`.

| Column | State | Column | State | Column | State |
| --- | --- | --- | --- | --- | --- |
| `cat__customer_state_AC` | Acre | `cat__customer_state_MA` | Maranhão | `cat__customer_state_RO` | Rondônia |
| `cat__customer_state_AL` | Alagoas | `cat__customer_state_MG` | Minas Gerais | `cat__customer_state_RR` | Roraima |
| `cat__customer_state_AM` | Amazonas | `cat__customer_state_MS` | Mato Grosso do Sul | `cat__customer_state_RS` | Rio Grande do Sul |
| `cat__customer_state_AP` | Amapá | `cat__customer_state_MT` | Mato Grosso | `cat__customer_state_SC` | Santa Catarina |
| `cat__customer_state_BA` | Bahia | `cat__customer_state_PA` | Pará | `cat__customer_state_SE` | Sergipe |
| `cat__customer_state_CE` | Ceará | `cat__customer_state_PB` | Paraíba | `cat__customer_state_SP` | São Paulo |
| `cat__customer_state_DF` | Distrito Federal | `cat__customer_state_PE` | Pernambuco | `cat__customer_state_TO` | Tocantins |
| `cat__customer_state_ES` | Espírito Santo | `cat__customer_state_PI` | Piauí | | |
| `cat__customer_state_GO` | Goiás | `cat__customer_state_PR` | Paraná | | |
| | | `cat__customer_state_RJ` | Rio de Janeiro | | |
| | | `cat__customer_state_RN` | Rio Grande do Norte | | |

## Product category indicators (21)

The order's **dominant category**: the category that appears on most of the order's items. Source:
`olist_order_items_dataset.csv` → `product_id` → `olist_products_dataset.csv` →
`product_category_name` → English name from `product_category_name_translation.csv`.

| Column | Category | Column | Category |
| --- | --- | --- | --- |
| `cat__top_category_auto` | auto | `cat__top_category_office_furniture` | office_furniture |
| `cat__top_category_baby` | baby | `cat__top_category_other` | any category outside the 20 most frequent |
| `cat__top_category_bed_bath_table` | bed_bath_table | `cat__top_category_perfumery` | perfumery |
| `cat__top_category_computers_accessories` | computers_accessories | `cat__top_category_pet_shop` | pet_shop |
| `cat__top_category_cool_stuff` | cool_stuff | `cat__top_category_sports_leisure` | sports_leisure |
| `cat__top_category_electronics` | electronics | `cat__top_category_stationery` | stationery |
| `cat__top_category_fashion_bags_accessories` | fashion_bags_accessories | `cat__top_category_telephony` | telephony |
| `cat__top_category_furniture_decor` | furniture_decor | `cat__top_category_toys` | toys |
| `cat__top_category_garden_tools` | garden_tools | `cat__top_category_unknown` | product has no category in the raw data |
| `cat__top_category_health_beauty` | health_beauty | `cat__top_category_watches_gifts` | watches_gifts |
| `cat__top_category_housewares` | housewares | | |

## Payment type indicators (4)

Most used payment type of the order. Source: `olist_order_payments_dataset.csv` → `payment_type`.

| Column | Meaning |
| --- | --- |
| `cat__main_payment_boleto` | bank slip (boleto bancário) |
| `cat__main_payment_credit_card` | credit card |
| `cat__main_payment_debit_card` | debit card |
| `cat__main_payment_voucher` | store voucher |

## Target (1)

| Column | Type | Meaning | Raw Olist source |
| --- | --- | --- | --- |
| `delivery_days` | integer | Days from the purchase to the delivery to the customer (0-209, mean 12.1, median 10). This is what the five regression models predict. | `olist_orders_dataset.csv`: `order_delivered_customer_date` minus `order_purchase_timestamp`, in days |

## Notes

- Every column is filled: the processed files contain no missing values.
- Numeric columns are imputed with the **training** median, so the same value is used for train and
  test. Categorical blocks are complete one-hot encodings, so a category unseen at fit time would be
  encoded as all zeros (`handle_unknown='ignore'`).
- In the `*_scaled.csv` files the numeric columns are standardised with the scaler fitted on the
  training set, which is why the tree-based models use the unscaled files and Linear Regression and
  KNN use the scaled ones.
