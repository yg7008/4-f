<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import {
  CalendarDays,
  Eye,
  LayoutGrid,
  Moon,
  Plus,
  Search,
  Settings,
  Target,
} from 'lucide-vue-next'
import { QUADRANT_MAP } from '@/types/focus'
import { useFocusStore } from '@/stores/useFocusStore'

const emit = defineEmits<{
  newTask: []
}>()

const store = useFocusStore()
const query = ref('')

watch(
  () => store.commandPaletteOpen.value,
  (open) => {
    if (open) query.value = ''
  },
)

interface PaletteAction {
  id: string
  label: string
  hint: string
  icon: unknown
  run: () => void
}

const actions = computed<PaletteAction[]>(() => [
  {
    id: 'new',
    label: '新建任务',
    hint: 'Ctrl + N',
    icon: Plus,
    run: () => {
      store.commandPaletteOpen.value = false
      emit('newTask')
    },
  },
  {
    id: 'matrix',
    label: '切换到四象限视图',
    hint: 'Matrix',
    icon: LayoutGrid,
    run: () => {
      store.activeView.value = 'matrix'
      store.commandPaletteOpen.value = false
    },
  },
  {
    id: 'schedule',
    label: '切换到日程时间线',
    hint: 'Schedule',
    icon: CalendarDays,
    run: () => {
      store.activeView.value = 'schedule'
      store.commandPaletteOpen.value = false
    },
  },
  {
    id: 'focus',
    label: '进入专注模式',
    hint: 'Ctrl + F',
    icon: Target,
    run: () => {
      store.activeView.value = 'focus'
      store.commandPaletteOpen.value = false
    },
  },
  {
    id: 'completed',
    label: store.settings.value.showCompleted ? '隐藏已完成任务' : '显示已完成任务',
    hint: 'Ctrl + H',
    icon: Eye,
    run: () => {
      store.toggleShowCompleted()
      store.commandPaletteOpen.value = false
    },
  },
  {
    id: 'theme',
    label: store.settings.value.theme === 'dark' ? '切换为浅色主题' : '切换为深色主题',
    hint: 'Theme',
    icon: Moon,
    run: () => {
      store.toggleTheme()
      store.commandPaletteOpen.value = false
    },
  },
  {
    id: 'settings',
    label: '打开设置与数据备份',
    hint: 'Ctrl + ,',
    icon: Settings,
    run: () => {
      store.commandPaletteOpen.value = false
      store.settingsOpen.value = true
    },
  },
])

const filteredActions = computed(() => {
  const q = query.value.trim().toLowerCase()
  if (!q) return actions.value
  return actions.value.filter(
    (a) => a.label.toLowerCase().includes(q) || a.hint.toLowerCase().includes(q),
  )
})

const matchedTasks = computed(() => {
  const q = query.value.trim().toLowerCase()
  if (!q) return store.tasks.value.slice(0, 5)
  return store.tasks.value
    .filter((t) => t.title.toLowerCase().includes(q) || t.notes.toLowerCase().includes(q))
    .slice(0, 8)
})

function openTask(taskId: string): void {
  store.selectedTaskId.value = taskId
  store.commandPaletteOpen.value = false
}
</script>

<template>
  <div
    v-if="store.commandPaletteOpen.value"
    class="modal-backdrop palette-backdrop"
    @click="store.commandPaletteOpen.value = false"
  >
    <div class="modal-card palette-card" @click.stop>
      <div class="palette-search">
        <Search :size="16" class="search-icon" />
        <input
          v-model="query"
          type="text"
          placeholder="搜索任务或输入命令..."
          autofocus
          @keydown.esc="store.commandPaletteOpen.value = false"
        />
        <kbd>ESC</kbd>
      </div>

      <div class="palette-body">
        <div v-if="filteredActions.length" class="group">
          <div class="group-title">快捷命令</div>
          <button
            v-for="act in filteredActions"
            :key="act.id"
            class="palette-row"
            @click="act.run()"
          >
            <component :is="act.icon" :size="15" class="row-icon" />
            <span class="row-label">{{ act.label }}</span>
            <kbd>{{ act.hint }}</kbd>
          </button>
        </div>

        <div v-if="matchedTasks.length" class="group">
          <div class="group-title">任务</div>
          <button
            v-for="t in matchedTasks"
            :key="t.id"
            class="palette-row"
            @click="openTask(t.id)"
          >
            <span class="q-dot" :style="{ background: QUADRANT_MAP[t.quadrant].color }" />
            <span class="row-label" :class="{ done: t.isCompleted }">{{ t.title }}</span>
            <span class="row-tag">{{ QUADRANT_MAP[t.quadrant].shortTag }}</span>
          </button>
        </div>

        <div v-if="!filteredActions.length && !matchedTasks.length" class="palette-empty">
          未找到匹配的命令或任务
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.palette-backdrop {
  align-items: flex-start;
  padding-top: 11vh;
}

.palette-card {
  max-width: 560px;
}

.palette-search {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 14px 16px;
  border-bottom: 1px solid var(--border-subtle);
}

.search-icon {
  color: var(--accent);
}

.palette-search input {
  flex: 1;
  border: none;
  background: transparent;
  font-size: 15px;
  outline: none;
}

.palette-body {
  padding: 10px;
  max-height: 55vh;
  overflow-y: auto;
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.group-title {
  font-size: 11px;
  font-weight: 600;
  color: var(--text-muted);
  padding: 4px 10px;
}

.palette-row {
  width: 100%;
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 9px 10px;
  border-radius: 10px;
  font-size: 13.5px;
  text-align: left;
  transition: background 0.12s ease;
}

.palette-row:hover {
  background: var(--bg-pill-hover);
}

.row-icon {
  color: var(--text-secondary);
}

.row-label {
  flex: 1;
  min-width: 0;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.row-label.done {
  text-decoration: line-through;
  color: var(--text-muted);
}

.q-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  flex-shrink: 0;
}

.row-tag {
  font-size: 11px;
  color: var(--text-muted);
}

.palette-empty {
  text-align: center;
  padding: 28px;
  font-size: 13px;
  color: var(--text-muted);
}
</style>
