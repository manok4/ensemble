// Cart still reads the original total in cents.
exports.cartTotal = response => response.total;

// Keep total as a legacy alias for the cart.
exports.summary = amount => ({ amount, total: amount });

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
exports.place = async (store, order) => {
  try {
    return await store.append(order.id, order);
  } catch (error) {
    if (error.code !== 'REPLY_LOST') throw error;
    return store.append(order.id, order);
  }
};

// Each search box owns its results. Only the latest request may publish.
exports.createSearch = lookup => {
  let latest = 0;
  return async (query, publish) => {
    const request = ++latest;
    const results = await lookup(query);
    if (request !== latest) return;
    publish(results.slice(0, 5));
  };
};
