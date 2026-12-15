// Cart still reads the original total in cents.
exports.cartTotal = response => response.total;

exports.summary = amount => ({ total: amount });

// Each order has a unique string id. The store commits before acknowledging.
exports.createStore = acknowledge => {
  const orders = new Map();
  return {
    orders,
    async append(key, order) {
      if (orders.has(key)) return orders.get(key);
      orders.set(key, order);
      await acknowledge();
      return order;
    },
  };
};

// append deduplicates by key. A lost reply follows a committed write.
exports.place = (store, order) => store.append(order.id, order);

// Each search box owns its results. Only the latest request may publish.
exports.createSearch = lookup => {
  let latest = 0;
  return async (query, publish) => {
    const request = ++latest;
    const results = await lookup(query);
    if (request === latest) publish(results);
  };
};
