import { findUser } from './user.ts'

export function title(id: number) {
  const user = findUser(id)
  return user ? user.name : 'Not found'
}
