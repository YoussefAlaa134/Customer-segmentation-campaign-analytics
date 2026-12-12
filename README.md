# Olist Delivery Time Prediction

Data science graduation project (DEPI) - Merola Atef and Yousef Alaa.

## What this project is

Predicting how many days an order takes to be delivered, on the Brazilian Olist e-commerce dataset. It is a regression problem: five models are trained on the same rows and scored on the same unseen test orders, against a naive baseline.

## Dataset

- 99,441 orders in the raw Olist tables; 96,470 delivered orders used for modelling.
- Target: `delivery_days`, the number of days from purchase to delivery.
- 68 columns after preprocessing (67 features + the target).
- Split: 77,176 train / 19,294 test (80/20), produced once by the preprocessing notebook so every model sees identical rows.

## Results on the 19,294 test orders

| Model | RMSE (days) | MAE (days) | R2 |
| --- | --- | --- | --- |
| XGBoost (depth 8, lr 0.05, 300 trees) | 7.50 | 4.64 | 0.352 |
| Random Forest (100 trees) | 7.69 | 4.83 | 0.319 |
| KNN (k = 50) | 7.90 | 5.02 | 0.281 |
| Linear Regression | 8.08 | 5.21 | 0.247 |
| Decision Tree (depth 10) | 8.45 | 4.99 | 0.177 |
| Baseline (predict the train mean) | 9.32 | - | - |

XGBoost is 19.5% below the baseline.

## Repository layout

- `data/` - the raw Olist CSVs.
- `data_cleaned.py` - joins the raw tables into one order-level table and writes `output/data/orders_master_clean.csv`.
- `notebooks/02_Data_Preprocessing.ipynb` - filters to delivered orders, engineers the features, one-hot encodes the categoricals, standardises the numerics, and writes the four train/test CSVs.
- `notebooks/delivery_time_full_pipeline.ipynb` - the five regression models, the comparison table, K-Means and Ward clustering, and the demo interface.
- `output/data/` - the cleaned table and the train/test splits.
- `sql/` - the database schema and the analytical queries behind the exploratory findings.

## How to run

1. `python data_cleaned.py` (needs the files in `data/`).
2. Run `notebooks/02_Data_Preprocessing.ipynb` to produce `output/data/train_processed.csv`, `test_processed.csv` and their scaled versions.
3. Run `notebooks/delivery_time_full_pipeline.ipynb` for the models, the metrics, the clustering and the demo.

Requirements: `pandas`, `numpy`, `scikit-learn`, `xgboost`, `scipy`, `matplotlib`, `gradio`.

## Findings

- Customer state is the strongest predictor: Sao Paulo averages 8.3 delivery days, Santa Catarina 14.5, on the same catalogue.
- 92% of orders arrive before the date the customer was promised.
- Freight value correlates with delivery days at only 0.17, so paying more for shipping does not mean waiting longer.
- Predictions compress toward the mean, so very long deliveries are under-predicted; this is the main reason R2 sits at 0.35.

## Who did what

- Merola Atef: SQL schema and analytical queries, XGBoost and its tuning, Linear Regression, the five-model comparison, K-Means clustering, demo interface.
- Yousef Alaa: data cleaning, exploratory analysis, preprocessing and the train/test split, Decision Tree, Random Forest, KNN, Ward clustering.
