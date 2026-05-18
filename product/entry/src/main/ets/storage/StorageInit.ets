import { UserInfo } from 'common'

/**
 * Storage initialization - MUST be imported first in EntryAbility
 * PersistentStorage.persistProp must be called before any AppStorage access
 */
export function initStorage(): void {
  PersistentStorage.persistProp('currentUser', null as UserInfo | null)
  PersistentStorage.persistProp('isLoggedIn', false)
}
