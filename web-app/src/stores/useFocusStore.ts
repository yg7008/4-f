import { computed, ref, watch } from 'vue'
import type {
  ActiveView,
  AppSettings,
  BackupPayload,
  FocusSessionRecord,
  QuadrantKey,
  StoredMedia,
  TaskItem,
  ThemeMode,
} from '@/types/focus'
import { DEFAULT_QUADRANT_NAMES } from '@/types/focus'
import {
  deleteMediaById,
  deleteTaskById,
  getAllFocusSessions,
  getAllTasks,
  getMediaByTask,
  isAppInitialized,
  loadSettings,
  markAppInitialized,
  putFocusSession,
  putMedia,
  putTask,
  replaceAllFocusSessions,
  replaceAllTasks,
  saveSettings,
} from '@/storage/db'
import { isTaskOverdue, parseQuickTask } from '@/utils/quickTaskParser'

function generateId(): string {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID()
  }
  return `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`
}

const tasks = ref<TaskItem[]>([])
const focusSessions = ref<FocusSessionRecord[]>([])
const settings = ref<AppSettings>(loadSettings())
const isReady = ref(false)

const activeView = ref<ActiveView>('matrix')
const focusQuadrant = ref<QuadrantKey>('urgentImportant')
const mobileMatrixQuadrant = ref<QuadrantKey | null>(null)
const selectedTaskId = ref<string | null>(null)
const searchQuery = ref('')

const commandPaletteOpen = ref(false)
const settingsOpen = ref(false)
const shortcutsOpen = ref(false)
const overdueModalOpen = ref(false)
const toastMessage = ref<string | null>(null)

const snoozedUntil = ref<Record<string, number>>({})
const nowTick = ref(Date.now())

let toastTimer: number | null = null
let overdueCheckTimer: number | null = null
let initializedOnce = false

function showToast(message: string): void {
  toastMessage.value = message
  if (toastTimer !== null) {
    window.clearTimeout(toastTimer)
  }
  toastTimer = window.setTimeout(() => {
    toastMessage.value = null
    toastTimer = null
  }, 2600)
}

function applyTheme(theme: ThemeMode): void {
  document.documentElement.setAttribute('data-theme', theme)
}

watch(
  settings,
  (val) => {
    saveSettings(val)
    applyTheme(val.theme)
  },
  { deep: true },
)

function createStarterTasks(): TaskItem[] {
  const now = new Date()
  const iso = now.toISOString()
  const today18 = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 18, 0, 0).toISOString()
  const tomorrow15 = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1, 15, 0, 0).toISOString()
  const nextWeek = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 4, 18, 0, 0).toISOString()

  return [
    {
      id: generateId(),
      title: '完成本周核心交付物评审',
      notes: '可直接点击任务卡片打开右侧详情抽屉，支持添加本地图片与文件附件。',
      quadrant: 'urgentImportant',
      dueDate: today18,
      isCompleted: false,
      createdAt: iso,
      updatedAt: iso,
      imageIds: [],
      attachmentIds: [],
    },
    {
      id: generateId(),
      title: '梳理下月产品路线图与关键里程碑',
      notes: '重要不紧急的事项决定长期复利，建议在专注模式中推进。',
      quadrant: 'notUrgentImportant',
      dueDate: nextWeek,
      isCompleted: false,
      createdAt: iso,
      updatedAt: iso,
      imageIds: [],
      attachmentIds: [],
    },
    {
      id: generateId(),
      title: '同步设计稿反馈并确认排期',
      notes: '可以拖拽任务卡片到任意象限快速重新分类。',
      quadrant: 'urgentNotImportant',
      dueDate: tomorrow15,
      isCompleted: false,
      createdAt: iso,
      updatedAt: iso,
      imageIds: [],
      attachmentIds: [],
    },
    {
      id: generateId(),
      title: '整理收藏夹与临时笔记',
      notes: '所有数据均保存在浏览器本地 IndexedDB，完全离线可用。',
      quadrant: 'notUrgentNotImportant',
      dueDate: null,
      isCompleted: false,
      createdAt: iso,
      updatedAt: iso,
      imageIds: [],
      attachmentIds: [],
    },
  ]
}

function checkOverduePopup(): void {
  nowTick.value = Date.now()
  if (!settings.value.overdueReminderEnabled) return
  const now = nowTick.value
  const activeOverdue = tasks.value.filter((t) => {
    if (!isTaskOverdue(t.dueDate, t.isCompleted, new Date(now))) return false
    const snooze = snoozedUntil.value[t.id]
    return !snooze || now >= snooze
  })
  if (activeOverdue.length > 0 && !overdueModalOpen.value) {
    overdueModalOpen.value = true
    if (
      settings.value.browserNotificationEnabled &&
      typeof Notification !== 'undefined' &&
      Notification.permission === 'granted'
    ) {
      new Notification('Focus 逾期提醒', {
        body: `你有 ${activeOverdue.length} 项任务已逾期：${activeOverdue[0].title}`,
      })
    }
  }
}

export async function initFocusStore(): Promise<void> {
  if (initializedOnce) return
  initializedOnce = true
  applyTheme(settings.value.theme)

  const [loadedTasks, loadedSessions] = await Promise.all([getAllTasks(), getAllFocusSessions()])
  if (loadedTasks.length === 0 && !isAppInitialized()) {
    const starter = createStarterTasks()
    await replaceAllTasks(starter)
    markAppInitialized()
    tasks.value = starter
  } else {
    tasks.value = loadedTasks
    if (!isAppInitialized()) {
      markAppInitialized()
    }
  }
  focusSessions.value = loadedSessions.sort((a, b) => b.completedAt.localeCompare(a.completedAt))
  isReady.value = true

  checkOverduePopup()
  if (overdueCheckTimer !== null) window.clearInterval(overdueCheckTimer)
  overdueCheckTimer = window.setInterval(checkOverduePopup, 60_000)
}

export function useFocusStore() {
  const filteredTasks = computed(() => {
    const q = searchQuery.value.trim().toLowerCase()
    return tasks.value.filter((task) => {
      if (!settings.value.showCompleted && task.isCompleted) return false
      if (!q) return true
      return (
        task.title.toLowerCase().includes(q) ||
        task.notes.toLowerCase().includes(q)
      )
    })
  })

  const selectedTask = computed(() => {
    if (!selectedTaskId.value) return null
    return tasks.value.find((t) => t.id === selectedTaskId.value) ?? null
  })

  const overdueTasks = computed(() => {
    const now = new Date(nowTick.value)
    return tasks.value
      .filter((t) => isTaskOverdue(t.dueDate, t.isCompleted, now))
      .sort((a, b) => (a.dueDate ?? '').localeCompare(b.dueDate ?? ''))
  })

  const stats = computed(() => {
    const total = tasks.value.length
    const completed = tasks.value.filter((t) => t.isCompleted).length
    const active = total - completed
    const overdue = overdueTasks.value.length
    const todayStr = new Date().toISOString().slice(0, 10)
    const todayFocusMinutes = focusSessions.value
      .filter((s) => s.completedAt.slice(0, 10) === todayStr)
      .reduce((acc, s) => acc + s.durationMinutes, 0)
    return { total, completed, active, overdue, todayFocusMinutes }
  })

  function tasksByQuadrant(quadrant: QuadrantKey): TaskItem[] {
    return filteredTasks.value
      .filter((t) => t.quadrant === quadrant)
      .sort((a, b) => {
        if (a.isCompleted !== b.isCompleted) return a.isCompleted ? 1 : -1
        if (a.dueDate && b.dueDate) return a.dueDate.localeCompare(b.dueDate)
        if (a.dueDate) return -1
        if (b.dueDate) return 1
        return b.updatedAt.localeCompare(a.updatedAt)
      })
  }

  async function addQuickTask(rawInput: string, quadrant: QuadrantKey): Promise<TaskItem | null> {
    const parsed = parseQuickTask(rawInput)
    if (!parsed.title) return null
    const nowIso = new Date().toISOString()
    const item: TaskItem = {
      id: generateId(),
      title: parsed.title,
      notes: '',
      quadrant,
      dueDate: parsed.dueDate ? parsed.dueDate.toISOString() : null,
      isCompleted: false,
      createdAt: nowIso,
      updatedAt: nowIso,
      imageIds: [],
      attachmentIds: [],
    }
    tasks.value = [item, ...tasks.value]
    await putTask(item)
    showToast(parsed.datePreview ? `已添加（${parsed.datePreview}）` : '已添加任务')
    return item
  }

  async function addTaskDirect(input: {
    title: string
    quadrant: QuadrantKey
    notes?: string
    dueDate?: string | null
  }): Promise<TaskItem | null> {
    const title = input.title.trim()
    if (!title) return null
    const nowIso = new Date().toISOString()
    const item: TaskItem = {
      id: generateId(),
      title,
      notes: input.notes?.trim() ?? '',
      quadrant: input.quadrant,
      dueDate: input.dueDate ?? null,
      isCompleted: false,
      createdAt: nowIso,
      updatedAt: nowIso,
      imageIds: [],
      attachmentIds: [],
    }
    tasks.value = [item, ...tasks.value]
    await putTask(item)
    showToast('已新建任务')
    return item
  }

  async function updateTask(
    id: string,
    patch: Partial<Omit<TaskItem, 'id' | 'createdAt'>>,
  ): Promise<void> {
    const idx = tasks.value.findIndex((t) => t.id === id)
    if (idx === -1) return
    const updated: TaskItem = {
      ...tasks.value[idx],
      ...patch,
      updatedAt: new Date().toISOString(),
    }
    tasks.value[idx] = updated
    await putTask(updated)
  }

  async function toggleTaskComplete(id: string): Promise<void> {
    const target = tasks.value.find((t) => t.id === id)
    if (!target) return
    await updateTask(id, { isCompleted: !target.isCompleted })
  }

  async function moveTask(id: string, targetQuadrant: QuadrantKey): Promise<void> {
    const target = tasks.value.find((t) => t.id === id)
    if (!target || target.quadrant === targetQuadrant) return
    await updateTask(id, { quadrant: targetQuadrant })
    showToast(`已移至「${settings.value.quadrantNames[targetQuadrant]}」`)
  }

  async function deleteTask(id: string): Promise<void> {
    tasks.value = tasks.value.filter((t) => t.id !== id)
    if (selectedTaskId.value === id) {
      selectedTaskId.value = null
    }
    await deleteTaskById(id)
    showToast('已删除任务')
  }

  async function clearCompletedTasks(): Promise<number> {
    const completed = tasks.value.filter((t) => t.isCompleted)
    if (completed.length === 0) return 0
    for (const item of completed) {
      await deleteTaskById(item.id)
    }
    tasks.value = tasks.value.filter((t) => !t.isCompleted)
    if (selectedTaskId.value && !tasks.value.some((t) => t.id === selectedTaskId.value)) {
      selectedTaskId.value = null
    }
    showToast(`已清理 ${completed.length} 项已完成任务`)
    return completed.length
  }

  async function addMediaToTask(taskId: string, files: FileList | File[], kind: 'image' | 'file'): Promise<StoredMedia[]> {
    const task = tasks.value.find((t) => t.id === taskId)
    if (!task) return []

    const created: StoredMedia[] = []
    for (const file of Array.from(files)) {
      const media: StoredMedia = {
        id: generateId(),
        taskId,
        kind,
        name: file.name,
        mimeType: file.type || 'application/octet-stream',
        size: file.size,
        blob: file,
        createdAt: new Date().toISOString(),
      }
      await putMedia(media)
      created.push(media)
    }

    if (created.length > 0) {
      const newIds = created.map((m) => m.id)
      if (kind === 'image') {
        await updateTask(taskId, { imageIds: [...task.imageIds, ...newIds] })
      } else {
        await updateTask(taskId, { attachmentIds: [...task.attachmentIds, ...newIds] })
      }
      showToast(kind === 'image' ? `已添加 ${created.length} 张图片` : `已添加 ${created.length} 个附件`)
    }
    return created
  }

  async function removeMediaFromTask(taskId: string, mediaId: string, kind: 'image' | 'file'): Promise<void> {
    const task = tasks.value.find((t) => t.id === taskId)
    if (!task) return
    await deleteMediaById(mediaId)
    if (kind === 'image') {
      await updateTask(taskId, { imageIds: task.imageIds.filter((id) => id !== mediaId) })
    } else {
      await updateTask(taskId, { attachmentIds: task.attachmentIds.filter((id) => id !== mediaId) })
    }
  }

  async function loadTaskMedia(taskId: string): Promise<StoredMedia[]> {
    return getMediaByTask(taskId)
  }

  async function recordFocusSession(
    quadrant: QuadrantKey,
    durationMinutes: number,
    task: TaskItem | null = null,
  ): Promise<void> {
    const record: FocusSessionRecord = {
      id: generateId(),
      quadrant,
      taskId: task?.id ?? null,
      taskTitle: task?.title ?? null,
      durationMinutes,
      completedAt: new Date().toISOString(),
    }
    focusSessions.value = [record, ...focusSessions.value]
    await putFocusSession(record)
    showToast(`完成 ${durationMinutes} 分钟专注！`)
  }

  function snoozeOverdueTask(taskId: string, hours = 1): void {
    snoozedUntil.value = {
      ...snoozedUntil.value,
      [taskId]: Date.now() + hours * 3_600_000,
    }
  }

  async function postponeTaskToTomorrow(taskId: string): Promise<void> {
    const now = new Date()
    const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1, 18, 0, 0)
    await updateTask(taskId, { dueDate: tomorrow.toISOString() })
    showToast('已顺延至明天 18:00')
  }

  function toggleTheme(): void {
    settings.value.theme = settings.value.theme === 'dark' ? 'light' : 'dark'
  }

  function toggleShowCompleted(): void {
    settings.value.showCompleted = !settings.value.showCompleted
    showToast(settings.value.showCompleted ? '已显示已完成任务' : '已隐藏已完成任务')
  }

  function updateQuadrantName(quadrant: QuadrantKey, name: string): void {
    const cleaned = name.trim() || DEFAULT_QUADRANT_NAMES[quadrant]
    settings.value.quadrantNames = {
      ...settings.value.quadrantNames,
      [quadrant]: cleaned,
    }
  }

  function resetQuadrantNames(): void {
    settings.value.quadrantNames = { ...DEFAULT_QUADRANT_NAMES }
    showToast('已恢复默认象限名称')
  }

  function exportBackupJson(): string {
    const payload: BackupPayload = {
      version: 1,
      exportedAt: new Date().toISOString(),
      tasks: tasks.value,
      settings: settings.value,
      focusSessions: focusSessions.value,
    }
    return JSON.stringify(payload, null, 2)
  }

  async function importBackupJson(rawText: string): Promise<number> {
    const parsed = JSON.parse(rawText) as Partial<BackupPayload>
    if (!parsed || !Array.isArray(parsed.tasks)) {
      throw new Error('无效的备份文件格式')
    }
    const validQuadrants = new Set<string>([
      'urgentImportant',
      'notUrgentImportant',
      'urgentNotImportant',
      'notUrgentNotImportant',
    ])
    const sanitized: TaskItem[] = parsed.tasks
      .filter((t): t is TaskItem => Boolean(t && typeof t.title === 'string'))
      .map((t) => ({
        id: typeof t.id === 'string' && t.id ? t.id : generateId(),
        title: t.title,
        notes: typeof t.notes === 'string' ? t.notes : '',
        quadrant: validQuadrants.has(t.quadrant) ? t.quadrant : 'urgentImportant',
        dueDate: typeof t.dueDate === 'string' ? t.dueDate : null,
        isCompleted: Boolean(t.isCompleted),
        createdAt: typeof t.createdAt === 'string' ? t.createdAt : new Date().toISOString(),
        updatedAt: typeof t.updatedAt === 'string' ? t.updatedAt : new Date().toISOString(),
        imageIds: Array.isArray(t.imageIds) ? t.imageIds : [],
        attachmentIds: Array.isArray(t.attachmentIds) ? t.attachmentIds : [],
      }))

    await replaceAllTasks(sanitized)
    tasks.value = sanitized

    if (parsed.settings) {
      settings.value = {
        ...settings.value,
        ...parsed.settings,
        quadrantNames: {
          ...DEFAULT_QUADRANT_NAMES,
          ...(parsed.settings.quadrantNames ?? {}),
        },
      }
    }

    if (Array.isArray(parsed.focusSessions)) {
      await replaceAllFocusSessions(parsed.focusSessions)
      focusSessions.value = parsed.focusSessions
    }

    selectedTaskId.value = null
    showToast(`已导入 ${sanitized.length} 项任务`)
    return sanitized.length
  }

  return {
    tasks,
    filteredTasks,
    focusSessions,
    settings,
    isReady,
    activeView,
    focusQuadrant,
    mobileMatrixQuadrant,
    selectedTaskId,
    selectedTask,
    searchQuery,
    commandPaletteOpen,
    settingsOpen,
    shortcutsOpen,
    overdueModalOpen,
    overdueTasks,
    toastMessage,
    stats,
    tasksByQuadrant,
    addQuickTask,
    addTaskDirect,
    updateTask,
    toggleTaskComplete,
    moveTask,
    deleteTask,
    clearCompletedTasks,
    addMediaToTask,
    removeMediaFromTask,
    loadTaskMedia,
    recordFocusSession,
    snoozeOverdueTask,
    postponeTaskToTomorrow,
    toggleTheme,
    toggleShowCompleted,
    updateQuadrantName,
    resetQuadrantNames,
    exportBackupJson,
    importBackupJson,
    showToast,
  }
}
