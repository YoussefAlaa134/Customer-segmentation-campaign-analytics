import pandas as pd, numpy as np, sqlite3
import os

U = 'data/'
O = 'output/'

os.makedirs(O + 'data', exist_ok=True)

r = lambda f, **k: pd.read_csv(U + f, **k)

log = []

def L(s):
    print(s)
    log.append(s)
cust=r('olist_customers_dataset.csv'); orders=r('olist_orders_dataset.csv')
items=r('olist_order_items_dataset.csv'); pay=r('olist_order_payments_dataset.csv')
rev=r('olist_order_reviews_dataset.csv'); prod=r('olist_products_dataset.csv')
sell=r('olist_sellers_dataset.csv'); tr=r('product_category_name_translation.csv')
geo=r('olist_geolocation_dataset.csv')

# ORDERS
dc=[c for c in orders.columns if c.endswith('_at') or 'date' in c or 'timestamp' in c]
for c in dc: orders[c]=pd.to_datetime(orders[c])
L(f"orders: parsed {len(dc)} date columns")
L(f"orders: status counts {orders.order_status.value_counts().to_dict()}")
bad=orders[(orders.order_status=='delivered')&orders.order_delivered_customer_date.isna()]
L(f"orders: {len(bad)} 'delivered' orders without delivery date -> excluded from delivery metrics")
orders['delivery_days']=(orders.order_delivered_customer_date-orders.order_purchase_timestamp).dt.days
orders['delay_days']=(orders.order_delivered_customer_date-orders.order_estimated_delivery_date).dt.days
orders['is_late']=(orders.delay_days>0).astype('float').where(orders.order_delivered_customer_date.notna())
neg=(orders.delivery_days<0).sum(); L(f"orders: {neg} negative delivery times")
orders['purchase_month']=orders.order_purchase_timestamp.dt.to_period('M').astype(str)
# drop Sep/Oct 2016 and late 2018 stub months? check
L("orders per month (head/tail): "+str(orders.purchase_month.value_counts().sort_index().iloc[[0,1,2,-3,-2,-1]].to_dict()))

# PRODUCTS
prod=prod.rename(columns={'product_name_lenght':'product_name_length','product_description_lenght':'product_description_length'})
prod=prod.merge(tr,on='product_category_name',how='left')
prod['category']=prod.product_category_name_english.fillna(prod.product_category_name).fillna('unknown')
L(f"products: {prod.product_category_name.isna().sum()} missing category -> 'unknown'; {(prod.product_category_name_english.isna()&prod.product_category_name.notna()).sum()} untranslated -> kept Portuguese name")
for c in ['product_weight_g','product_length_cm','product_height_cm','product_width_cm']:
    prod[c]=prod[c].fillna(prod[c].median())
prod['product_photos_qty']=prod.product_photos_qty.fillna(0)

# REVIEWS
n=len(rev); rev['review_creation_date']=pd.to_datetime(rev.review_creation_date)
rev=rev.sort_values('review_creation_date').drop_duplicates('order_id',keep='last')
L(f"reviews: {n-len(rev)} extra reviews removed (1 per order kept, latest)")
rev['has_comment']=rev.review_comment_message.notna()
rev=rev[['order_id','review_score','has_comment']]

# PAYMENTS
L(f"payments: types {pay.payment_type.value_counts().to_dict()}")
L(f"payments: {(pay.payment_value==0).sum()} zero-value rows, {(pay.payment_type=='not_defined').sum()} 'not_defined' -> removed")
pay=pay[(pay.payment_type!='not_defined')]
pay=pay[~((pay.payment_value==0)&(pay.payment_type!='voucher'))]
pay_o=pay.groupby('order_id').agg(payment_value=('payment_value','sum'),n_payments=('payment_sequential','count'),
    max_installments=('payment_installments','max'),
    main_payment=('payment_type',lambda s:s.value_counts().index[0]),
    used_voucher=('payment_type',lambda s:(s=='voucher').any())).reset_index()

# ITEMS
L(f"items: price outliers >p99.9 = {(items.price>items.price.quantile(.999)).sum()} (kept, real high-ticket items); max price {items.price.max()}")
items['shipping_limit_date']=pd.to_datetime(items.shipping_limit_date)
items=items.merge(prod[['product_id','category']],on='product_id',how='left')
items['category']=items.category.fillna('unknown')
items['gross']=items.price+items.freight_value
it_o=items.groupby('order_id').agg(n_items=('order_item_id','count'),items_value=('price','sum'),freight=('freight_value','sum'),
    n_sellers=('seller_id','nunique'),top_category=('category',lambda s:s.value_counts().index[0])).reset_index()

# GEO
before=len(geo); geo=geo.groupby('geolocation_zip_code_prefix').agg(lat=('geolocation_lat','mean'),lng=('geolocation_lng','mean')).reset_index()
L(f"geolocation: {before:,} rows -> {len(geo):,} (one centroid per zip prefix)")

# CUSTOMERS
L(f"customers: {cust.customer_id.nunique():,} customer_id vs {cust.customer_unique_id.nunique():,} real customers -> use customer_unique_id")
for c in ['customer_city']: cust[c]=cust[c].str.strip().str.title()
sell['seller_city']=sell.seller_city.str.strip().str.title()

# MASTER
m=(orders.merge(cust,on='customer_id').merge(it_o,on='order_id',how='left').merge(pay_o,on='order_id',how='left').merge(rev,on='order_id',how='left'))
L(f"master order table: {m.shape}")
L(f"orders without items: {m.n_items.isna().sum()} (mostly canceled/unavailable) ; without payment: {m.payment_value.isna().sum()}")

# save
con=sqlite3.connect(O+'data/olist.db')
for name,df in dict(customers=cust,orders=orders,order_items=items,products=prod,sellers=sell,payments=pay,reviews=rev,geo=geo,orders_master=m).items():
    df.to_sql(name,con,if_exists='replace',index=False)
m.to_csv(O+'data/orders_master_clean.csv',index=False)
open(O+'data/cleaning_log.txt','w').write('\n'.join(log))