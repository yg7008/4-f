export type QuadrantKey =
  | 'urgentImportant'
  | 'notUrgentImportant'
  | 'urgentNotImportant'
  | 'notUrgentNotImportant'

export type ActiveView = 'matrix' | 'schedule' | 'focus'
export type ThemeMode = 'dark' | 'light'

export interface QuadrantMeta {
  key: QuadrantKey
  shortTag: 'Q1' | 'Q2' | 'Q3' | 'Q4'
  defaultTitle: string
  actionHint: string
  color: string
  rgb: string
}

export const QUADRANTS: readonly QuadrantMeta[] = [
  {
    key: 'urgentImportant',
    shortTag: 'Q1',
    defaultTitle: '重要且紧急',
    actionHint: '立即处理',
    color: '#FF4757',
    rgb: '255, 71, 87',
  },
  {
    key: 'notUrgentImportant',
    shortTag: 'Q2',
    defaultTitle: '重要不紧急',
    actionHint: '计划安排',
    color: '#2ED573',
    rgb: '46, 213, 115',
  },
  {
    key: 'urgentNotImportant',
    shortTag: 'Q3',
    defaultTitle: '紧急不重要',
    actionHint: '委托/速办',
    color: '#FFA726',
    rgb: '255, 167, 38',
  },
  {
    key: 'notUrgentNotImportant',
    shortTag: 'Q4',
    defaultTitle: '不重要不紧急',
    actionHint: '暂缓/舍弃',
    color: '#747D8C',
    rgb: '116, 125, 140',
  },
] as const

export const QUADRANT_MAP: Record<QuadrantKey, QuadrantMeta> = {
  urgentImportant: QUADRANTS[0],
  notUrgentImportant: QUADRANTS[1],
  urgentNotImportant: QUADRANTS[2],
  notUrgentNotImportant: QUADRANTS[3],
}

export const DEFAULT_QUADRANT_NAMES: Record<QuadrantKey, string> = {
  urgentImportant: '重要且紧急',
  notUrgentImportant: '重要不紧急',
  urgentNotImportant: '紧急不重要',
  notUrgentNotImportant: '不重要不紧急',
}

export interface TaskItem {
  id: string
  title: string
  notes: string
  quadrant: QuadrantKey
  dueDate: string | null
  isCompleted: boolean
  createdAt: string
  updatedAt: string
  imageIds: string[]
  attachmentIds: string[]
}

export interface StoredMedia {
  id: string
  taskId: string
  kind: 'image' | 'file'
  name: string
  mimeType: string
  size: number
  blob: Blob
  createdAt: string
}

export interface FocusSessionRecord {
  id: string
  quadrant: QuadrantKey
  taskId: string | null
  taskTitle: string | null
  durationMinutes: number
  completedAt: string
}

export interface AppSettings {
  theme: ThemeMode
  showCompleted: boolean
  overdueReminderEnabled: boolean
  browserNotificationEnabled: boolean
  quadrantNames: Record<QuadrantKey, string>
}

export interface BackupPayload {
  version: number
  exportedAt: string
  tasks: TaskItem[]
  settings: AppSettings
  focusSessions: FocusSessionRecord[]
}
