import type { AppSettings, FocusSessionRecord, StoredMedia, TaskItem } from '@/types/focus'
import { DEFAULT_QUADRANT_NAMES } from '@/types/focus'

const DB_NAME = 'focus-web-offline-db'
const DB_VERSION = 1

const STORE_TASKS = 'tasks'
const STORE_MEDIA = 'media'
const STORE_SESSIONS = 'focusSessions'

const SETTINGS_KEY = 'focus_web_settings_v1'
const INITIALIZED_KEY = 'focus_web_initialized_v1'

let dbPromise: Promise<IDBDatabase> | null = null

function openDb(): Promise<IDBDatabase> {
  if (dbPromise) return dbPromise

  dbPromise = new Promise((resolve, reject) => {
    const request = indexedDB.open(DB_NAME, DB_VERSION)

    request.onupgradeneeded = () => {
      const db = request.result
      if (!db.objectStoreNames.contains(STORE_TASKS)) {
        db.createObjectStore(STORE_TASKS, { keyPath: 'id' })
      }
      if (!db.objectStoreNames.contains(STORE_MEDIA)) {
        const mediaStore = db.createObjectStore(STORE_MEDIA, { keyPath: 'id' })
        mediaStore.createIndex('by_taskId', 'taskId', { unique: false })
      }
      if (!db.objectStoreNames.contains(STORE_SESSIONS)) {
        db.createObjectStore(STORE_SESSIONS, { keyPath: 'id' })
      }
    }

    request.onsuccess = () => resolve(request.result)
    request.onerror = () => reject(request.error ?? new Error('Failed to open IndexedDB'))
  })

  return dbPromise
}

function reqToPromise<T>(request: IDBRequest<T>): Promise<T> {
  return new Promise((resolve, reject) => {
    request.onsuccess = () => resolve(request.result)
    request.onerror = () => reject(request.error)
  })
}

function txDone(tx: IDBTransaction): Promise<void> {
  return new Promise((resolve, reject) => {
    tx.oncomplete = () => resolve()
    tx.onerror = () => reject(tx.error)
    tx.onabort = () => reject(tx.error)
  })
}

export async function getAllTasks(): Promise<TaskItem[]> {
  const db = await openDb()
  const tx = db.transaction(STORE_TASKS, 'readonly')
  return reqToPromise(tx.objectStore(STORE_TASKS).getAll())
}

export async function putTask(task: TaskItem): Promise<void> {
  const db = await openDb()
  const tx = db.transaction(STORE_TASKS, 'readwrite')
  tx.objectStore(STORE_TASKS).put({
    ...task,
    imageIds: [...task.imageIds],
    attachmentIds: [...task.attachmentIds],
  })
  await txDone(tx)
}

export async function deleteTaskById(taskId: string): Promise<void> {
  const db = await openDb()
  const tx = db.transaction([STORE_TASKS, STORE_MEDIA], 'readwrite')
  tx.objectStore(STORE_TASKS).delete(taskId)
  const mediaIndex = tx.objectStore(STORE_MEDIA).index('by_taskId')
  const keys = await reqToPromise(mediaIndex.getAllKeys(taskId))
  for (const key of keys) {
    tx.objectStore(STORE_MEDIA).delete(key)
  }
  await txDone(tx)
}

export async function replaceAllTasks(tasks: TaskItem[]): Promise<void> {
  const db = await openDb()
  const tx = db.transaction(STORE_TASKS, 'readwrite')
  const store = tx.objectStore(STORE_TASKS)
  store.clear()
  for (const task of tasks) {
    store.put({
      ...task,
      imageIds: [...task.imageIds],
      attachmentIds: [...task.attachmentIds],
    })
  }
  await txDone(tx)
}

export async function putMedia(media: StoredMedia): Promise<void> {
  const db = await openDb()
  const tx = db.transaction(STORE_MEDIA, 'readwrite')
  tx.objectStore(STORE_MEDIA).put(media)
  await txDone(tx)
}

export async function getMediaByTask(taskId: string): Promise<StoredMedia[]> {
  const db = await openDb()
  const tx = db.transaction(STORE_MEDIA, 'readonly')
  const index = tx.objectStore(STORE_MEDIA).index('by_taskId')
  return reqToPromise(index.getAll(taskId))
}

export async function deleteMediaById(mediaId: string): Promise<void> {
  const db = await openDb()
  const tx = db.transaction(STORE_MEDIA, 'readwrite')
  tx.objectStore(STORE_MEDIA).delete(mediaId)
  await txDone(tx)
}

export async function getAllFocusSessions(): Promise<FocusSessionRecord[]> {
  const db = await openDb()
  const tx = db.transaction(STORE_SESSIONS, 'readonly')
  return reqToPromise(tx.objectStore(STORE_SESSIONS).getAll())
}

export async function putFocusSession(record: FocusSessionRecord): Promise<void> {
  const db = await openDb()
  const tx = db.transaction(STORE_SESSIONS, 'readwrite')
  tx.objectStore(STORE_SESSIONS).put(record)
  await txDone(tx)
}

export async function replaceAllFocusSessions(records: FocusSessionRecord[]): Promise<void> {
  const db = await openDb()
  const tx = db.transaction(STORE_SESSIONS, 'readwrite')
  const store = tx.objectStore(STORE_SESSIONS)
  store.clear()
  for (const r of records) {
    store.put(r)
  }
  await txDone(tx)
}

export function loadSettings(): AppSettings {
  const defaults: AppSettings = {
    theme: 'dark',
    showCompleted: true,
    overdueReminderEnabled: true,
    browserNotificationEnabled: false,
    quadrantNames: { ...DEFAULT_QUADRANT_NAMES },
  }

  try {
    const raw = localStorage.getItem(SETTINGS_KEY)
    if (!raw) return defaults
    const parsed = JSON.parse(raw) as Partial<AppSettings>
    return {
      theme: parsed.theme === 'light' ? 'light' : 'dark',
      showCompleted: typeof parsed.showCompleted === 'boolean' ? parsed.showCompleted : true,
      overdueReminderEnabled:
        typeof parsed.overdueReminderEnabled === 'boolean' ? parsed.overdueReminderEnabled : true,
      browserNotificationEnabled:
        typeof parsed.browserNotificationEnabled === 'boolean' ? parsed.browserNotificationEnabled : false,
      quadrantNames: {
        ...DEFAULT_QUADRANT_NAMES,
        ...(parsed.quadrantNames ?? {}),
      },
    }
  } catch {
    return defaults
  }
}

export function saveSettings(settings: AppSettings): void {
  try {
    localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings))
  } catch {
    // ignore storage quota errors
  }
}

export function isAppInitialized(): boolean {
  return localStorage.getItem(INITIALIZED_KEY) === '1'
}

export function markAppInitialized(): void {
  localStorage.setItem(INITIALIZED_KEY, '1')
}
