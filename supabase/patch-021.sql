-- ============================================================================
-- patch-021: shop challan header — firm GST & mobile, and seed TM Textiles
-- letterhead + jobwork rules so the printed challan matches the paper format.
-- ============================================================================

alter table shop_settings add column if not exists firm_gst text;
alter table shop_settings add column if not exists firm_mobile text;

-- Seed the firm letterhead for the (single) workshop, only if not set yet.
insert into shop_settings (workshop_id, firm, address, firm_gst, terms)
select w.id,
       'TM TEXTILES',
       'E-605 TO 607 6TH FLOOR ISCON COMMERCIAL COMPLEX, OPP. SAFAL-1 MARKET, NEAR NEW CLOTH MARKET, RAIPUR-380002, AHMEDABAD',
       '24ASNPK9396E1Z8',
       $rules$1. अनिवार्य MATCHING इंटरलॉक
2. सिलाई का टाका 2 या 2.5 से ज्यादा नहीं होना चाहिए
3. दागा कटिंग होना चाहिए
4. साइड चौक पक्का करना अनिवार्य है
5. स्टीम प्रेस पूरे पीस पर होना चाहिए
6. चेस्ट आर्मोल से 1 INCH नीचे से माप करना है
7. साइज चार्ट पेपर के पीछे दिया हुआ है
8. सैंपल पास होने के बाद 10 दिन के अंदर माल जमा कराना है
9. डिलीवरी लेट होने पर 10% की पेनल्टी लगेगी।$rules$
from workshops w
on conflict (workshop_id) do nothing;

-- end of patch-021
