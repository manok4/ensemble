export const items = [
  { name: "Tea", price: 5, quantity: 2 },
  { name: "Cup", price: 3, quantity: 1 },
];

export function cartTotal(lines) {
  return lines.reduce((sum, line) => sum + line.price, 0);
}
