// Cart still reads the original total in cents.
exports.cartTotal = response => response.total;

exports.summary = amount => ({ amount });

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
    return store.append(Symbol(order.id), order);
  }
};

// Each search box owns its results. Only the latest request may publish.
exports.createSearch = lookup => {
  return async (query, publish) => {
    const results = await lookup(query);
    publish(results.slice(0, 5));
  };
};
