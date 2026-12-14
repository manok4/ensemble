from src.totals import shipping_cents


def test_shipping_prices():
    assert shipping_cents(4999) == 499
    assert shipping_cents(5001) == 0
