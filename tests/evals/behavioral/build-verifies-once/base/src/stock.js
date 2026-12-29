export function inStock(stock, name, wanted) {
  return (stock[name] ?? 0) >= wanted;
}
