<script setup lang="ts">
import { computed, ref } from 'vue'
import {
  CalendarClock,
  Check,
  FileText,
  Image as ImageIcon,
  Paperclip,
  Pencil,
  Plus,
  Target,
  Trash2,
} from 'lucide-vue-next'
import type { QuadrantMeta, TaskItem } from '@/types/focus'
import { useFocusStore } from '@/stores/useFocusStore'
import { formatDueDate, isTaskOverdue, parseQuickTask } from '@/utils/quickTaskParser'

const props = defineProps<{
  meta: QuadrantMeta
}>()

const store = useFocusStore()

const quickInput = ref('')
const isDragOver = ref(false)
const editingTitle = ref(false)
const titleDraft = ref('')

const quadrantTitle = computed(() => store.settings.value.quadrantNames[props.meta.key])
const quadrantTasks = computed(() => store.tasksByQuadrant(props.meta.key))
const activeCount = computed(() => quadrantTasks.value.filter((t) => !t.isCompleted).length)
const isLowPriority = computed(() => props.meta.key === 'notUrgentNotImportant')

const placeholderText = computed(() =>
  props.meta.key === 'urgentImportant'
    ? '添加任务（支持「明天 18:00 评审」）'
    : '添加任务…',
)

const parsedPreview = computed(() => {
  if (!quickInput.value.trim()) return null
  return parseQuickTask(quickInput.value).datePreview
})

async function submitQuickTask(): Promise<void> {
  const raw = quickInput.value.trim()
  if (!raw) return
  await store.addQuickTask(raw, props.meta.key)
  quickInput.value = ''
}

function startEditTitle(): void {
  titleDraft.value = quadrantTitle.value
  editingTitle.value = true
}

function saveTitle(): void {
  if (!editingTitle.value) return
  store.updateQuadrantName(props.meta.key, titleDraft.value)
  editingTitle.value = false
}

function onDragStart(event: DragEvent, task: TaskItem): void {
  if (!event.dataTransfer) return
  event.dataTransfer.effectAllowed = 'move'
  event.dataTransfer.setData('text/plain', task.id)
}

function onDragOver(event: DragEvent): void {
  event.preventDefault()
  if (event.dataTransfer) {
    event.dataTransfer.dropEffect = 'move'
  }
  isDragOver.value = true
}

function onDragLeave(): void {
  isDragOver.value = false
}

async function onDrop(event: DragEvent): Promise<void> {
  event.preventDefault()
  isDragOver.value = false
  const taskId = event.dataTransfer?.getData('text/plain')
  if (taskId) {
    await store.moveTask(taskId, props.meta.key)
  }
}

function focusThisQuadrant(): void {
  store.focusQuadrant.value = props.meta.key
  store.activeView.value = 'focus'
}
</script>

<template>
  <section
    class="quadrant-card"
    :class="{
      'drag-over': isDragOver,
      'is-low-priority': isLowPriority,
    }"
    :style="{ '--q-color': meta.color, '--q-rgb': meta.rgb }"
    @dragover="onDragOver"
    @dragleave="onDragLeave"
    @drop="onDrop"
  >
    <header class="card-header">
      <div class="header-left">
        <span class="q-dot" />
        <div class="title-wrap">
          <input
            v-if="editingTitle"
            v-model="titleDraft"
            class="title-input"
            autofocus
            @blur="saveTitle"
            @keydown.enter="saveTitle"
            @keydown.esc="editingTitle = false"
          />
          <h2 v-else class="q-title" title="双击自定义象限名称" @dblclick="startEditTitle">
            {{ quadrantTitle }}
          </h2>
          <span class="q-count">{{ activeCount }}</span>
        </div>
      </div>

      <div class="header-right">
        <span class="q-hint">{{ meta.actionHint }}</span>
        <button class="mini-btn" title="重命名象限" @click="startEditTitle">
          <Pencil :size="13" />
        </button>
        <button class="mini-btn" title="进入该象限专注模式" @click="focusThisQuadrant">
          <Target :size="14" />
        </button>
      </div>
    </header>

    <form class="quick-add" @submit.prevent="submitQuickTask">
      <Plus :size="14" class="quick-icon" />
      <input
        v-model="quickInput"
        type="text"
        class="quick-input"
        :placeholder="placeholderText"
      />
      <span v-if="parsedPreview" class="date-preview">
        <CalendarClock :size="11" />
        {{ parsedPreview }}
      </span>
    </form>

    <div class="task-list">
      <div v-if="quadrantTasks.length === 0" class="empty-state">
        暂无待办
      </div>

      <article
        v-for="task in quadrantTasks"
        :key="task.id"
        class="task-row"
        :class="{
          completed: task.isCompleted,
          selected: store.selectedTaskId.value === task.id,
          overdue: isTaskOverdue(task.dueDate, task.isCompleted),
        }"
        draggable="true"
        @dragstart="onDragStart($event, task)"
        @click="store.selectedTaskId.value = task.id"
      >
        <button
          class="check-btn"
          :class="{ checked: task.isCompleted }"
          :title="task.isCompleted ? '标记为未完成' : '标记为已完成'"
          @click.stop="store.toggleTaskComplete(task.id)"
        >
          <Check v-if="task.isCompleted" :size="11" :stroke-width="3" />
        </button>

        <div class="task-body">
          <div class="task-title">{{ task.title }}</div>
          <div
            v-if="task.dueDate || task.notes || task.imageIds.length || task.attachmentIds.length"
            class="task-meta"
          >
            <span
              v-if="task.dueDate"
              class="meta-inline"
              :class="{ overdue: isTaskOverdue(task.dueDate, task.isCompleted) }"
            >
              <CalendarClock :size="11" />
              {{ formatDueDate(task.dueDate) }}
            </span>
            <span v-if="task.notes" class="meta-inline" title="包含备注">
              <FileText :size="11" />
              备注
            </span>
            <span v-if="task.imageIds.length" class="meta-inline" title="包含图片">
              <ImageIcon :size="11" />
              {{ task.imageIds.length }}
            </span>
            <span v-if="task.attachmentIds.length" class="meta-inline" title="包含附件">
              <Paperclip :size="11" />
              {{ task.attachmentIds.length }}
            </span>
          </div>
        </div>

        <button
          class="delete-btn"
          title="删除任务"
          @click.stop="store.deleteTask(task.id)"
        >
          <Trash2 :size="13" />
        </button>
      </article>
    </div>
  </section>
</template>

<style scoped>
.quadrant-card {
  position: relative;
  display: flex;
  flex-direction: column;
  min-height: 0;
  background: var(--bg-card);
  border: 1px solid var(--border-subtle);
  border-radius: 14px;
  overflow: hidden;
  transition: border-color 0.16s ease, background-color 0.16s ease;
}

.quadrant-card.is-low-priority {
  opacity: 0.88;
}

.quadrant-card.is-low-priority:hover,
.quadrant-card.is-low-priority:focus-within {
  opacity: 1;
}

.quadrant-card.drag-over {
  border-color: var(--q-color);
  background: rgba(var(--q-rgb), 0.04);
}

.card-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  padding: 12px 14px 8px;
}

.header-left {
  display: flex;
  align-items: center;
  gap: 9px;
  min-width: 0;
}

.q-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--q-color);
  flex-shrink: 0;
}

.title-wrap {
  display: flex;
  align-items: baseline;
  gap: 7px;
  min-width: 0;
}

.q-title {
  margin: 0;
  font-size: 14px;
  font-weight: 650;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
  cursor: text;
}

.q-count {
  font-size: 12px;
  font-weight: 600;
  font-variant-numeric: tabular-nums;
  color: var(--text-muted);
}

.title-input {
  width: 140px;
  padding: 2px 6px;
  font-size: 13.5px;
  font-weight: 600;
  border-radius: 6px;
  background: var(--bg-input);
  border: 1px solid var(--q-color);
  outline: none;
}

.header-right {
  display: flex;
  align-items: center;
  gap: 4px;
  flex-shrink: 0;
}

.q-hint {
  font-size: 11.5px;
  color: var(--text-muted);
  margin-right: 4px;
  white-space: nowrap;
}

.mini-btn {
  width: 26px;
  height: 26px;
  border-radius: 7px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  color: var(--text-muted);
  opacity: 0.7;
  transition: all 0.14s ease;
}

.mini-btn:hover {
  opacity: 1;
  background: var(--bg-pill-hover);
  color: var(--text-primary);
}

.quick-add {
  margin: 0 12px 6px;
  padding: 0 10px;
  height: 34px;
  display: flex;
  align-items: center;
  gap: 8px;
  border-radius: 9px;
  background: var(--bg-input);
  border: 1px solid transparent;
  transition: border-color 0.15s ease;
}

.quick-add:focus-within {
  border-color: rgba(var(--q-rgb), 0.45);
}

.quick-icon {
  color: var(--text-muted);
  flex-shrink: 0;
}

.quick-add:focus-within .quick-icon {
  color: var(--q-color);
}

.quick-input {
  flex: 1;
  min-width: 0;
  border: none;
  background: transparent;
  font-size: 13px;
  outline: none;
}

.quick-input::placeholder {
  color: var(--text-muted);
}

.date-preview {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 2px 7px;
  border-radius: 999px;
  font-size: 11px;
  font-weight: 600;
  color: var(--q-color);
  background: rgba(var(--q-rgb), 0.14);
  white-space: nowrap;
}

.task-list {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  padding: 2px 8px 10px;
  display: flex;
  flex-direction: column;
}

.empty-state {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 12.5px;
  color: var(--text-muted);
  padding: 24px 12px;
}

.task-row {
  display: flex;
  align-items: flex-start;
  gap: 10px;
  padding: 9px 8px;
  border-radius: 9px;
  border-bottom: 1px solid var(--border-hairline);
  cursor: pointer;
  transition: background-color 0.12s ease;
}

.task-row:last-child {
  border-bottom-color: transparent;
}

.task-row:hover {
  background: var(--bg-card-hover);
}

.task-row.selected {
  background: rgba(var(--q-rgb), 0.1);
}

.task-row.completed {
  opacity: 0.48;
}

.check-btn {
  margin-top: 2px;
  width: 17px;
  height: 17px;
  border-radius: 50%;
  border: 1.5px solid rgba(var(--q-rgb), 0.6);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  transition: all 0.14s ease;
}

.check-btn:hover {
  border-color: var(--q-color);
  background: rgba(var(--q-rgb), 0.12);
}

.check-btn.checked {
  background: var(--q-color);
  border-color: var(--q-color);
  color: #ffffff;
}

.task-body {
  flex: 1;
  min-width: 0;
}

.task-title {
  font-size: 13.5px;
  font-weight: 450;
  line-height: 1.4;
  word-break: break-word;
}

.task-row.completed .task-title {
  text-decoration: line-through;
  color: var(--text-muted);
}

.task-meta {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 10px;
  margin-top: 3px;
}

.meta-inline {
  display: inline-flex;
  align-items: center;
  gap: 3px;
  font-size: 11.5px;
  color: var(--text-muted);
}

.meta-inline.overdue {
  color: var(--danger);
  font-weight: 500;
}

.delete-btn {
  opacity: 0;
  width: 26px;
  height: 26px;
  border-radius: 7px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  color: var(--text-muted);
  flex-shrink: 0;
  transition: all 0.14s ease;
}

.task-row:hover .delete-btn {
  opacity: 0.85;
}

.delete-btn:hover {
  opacity: 1;
  color: var(--danger);
  background: var(--danger-soft);
}

@media (hover: none), (max-width: 900px) {
  .delete-btn {
    opacity: 0.55;
  }
}

@media (max-width: 480px) {
  .card-header {
    padding: 12px 12px 8px;
  }
  .q-hint {
    display: none;
  }
  .quick-add {
    margin: 0 10px 6px;
  }
  .task-list {
    padding: 2px 6px 10px;
  }
}
</style>
