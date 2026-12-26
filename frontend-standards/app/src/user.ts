export interface User {
  id: number
  name: string
}

const users: User[] = [{ id: 1, name: 'Ann' }]

export function findUser(id: number) {
  return users.find((u) => u.id === id)
}
