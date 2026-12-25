// The frontend: turns the response into what the user reads.
export function orderLine(order) {
  return `Order ${order.id}: $${Number(order.total).toFixed(2)}`
}
