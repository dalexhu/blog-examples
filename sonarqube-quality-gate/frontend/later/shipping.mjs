const rates = { CA: 900, US: 1200 }

export function shipping(order) {
  if (order.total >= 10000) {
    return 0
  }
  const rate = rates[order.country]
  if (rate === undefined) {
    throw new Error(`no rate for ${order.country}`)
  }
  if (order.express) {
    return rate * 2
  }
  return rate
}

export function label(order) {
  const parts = [order.name, order.street]
  if (order.unit) {
    parts.push(`Unit ${order.unit}`)
  }
  parts.push(`${order.city} ${order.zip}`)
  if (order.country !== 'CA') {
    parts.push(order.country)
  }
  return parts.join('\n')
}

export function parcels(items, max) {
  const result = []
  let current = []
  for (const item of items) {
    if (current.length === max) {
      result.push(current)
      current = []
    }
    current.push(item)
  }
  if (current.length > 0) {
    result.push(current)
  }
  return result
}
