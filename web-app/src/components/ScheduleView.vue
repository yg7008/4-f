<script setup lang="ts">
import { computed } from 'vue'
import { CalendarClock, CalendarDays, Check, ClockArrowUp, Plus, Trash2 } from 'lucide-vue-next'
import type { TaskItem } from '@/types/focus'
import { QUADRANT_MAP } from '@/types/focus'
import { useFocusStore } from '@/stores/useFocusStore'
import { formatDueDate, isTaskOverdue } from '@/utils/quickTaskParser'

defineEmits<{
  newTask: []
}>()

const store = useFocusStore()

interface ScheduleSection {
  key: string
  title: string
  color: string
  items: TaskItem[]
}

const sections = computed<ScheduleSection[]>(() => {
  const now = new Date()
  const todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime()
  const tomorrowStart = todayStart + 86_400_000
  const dayAfterStart = todayStart + 2 * 86_400_000
  const weekEnd = todayStart + 7 * 86_400_000

  const overdue: TaskItem[] = []
  const today: TaskItem[] = []
  const tomorrow: TaskItem[] = []
  const thisWeek: TaskItem[] = []
  const later: TaskItem[] = []
  const unscheduled: TaskItem[] = []

  for (const t of store.filteredTasks.value) {
    if (!t.dueDate) {
      unscheduled.push(t)
      continue
    }
    const ts = new Date(t.dueDate).getTime()
    if (!t.isCompleted && ts < now.getTime()) {
      overdue.push(t)
    } else if (ts >= todayStart && ts < tomorrowStart) {
      today.push(t)
    } else if (ts >= tomorrowStart && ts < dayAfterStart) {
      tomorrow.push(t)
    } else if (ts >= dayAfterStart && ts < weekEnd) {
      thisWeek.push(t)
    } else if (ts < todayStart) {
      overdue.push(t)
    } else {
      later.push(t)
    }
  }

  const byDue = (a: TaskItem, b: TaskItem) => {
    if (a.isCompleted !== b.isCompleted) return a.isCompleted ? 1 : -1
    if (a.dueDate && b.dueDate) return a.dueDate.localeCompare(b.dueDate)
    return b.updatedAt.localeCompare(a.updatedAt)
  }

  const result: ScheduleSection[] = []
  if (overdue.length) result.push({ key: 'overdue', title: '已逾期', color: '#FF4757', items: overdue.sort(byDue) })
  result.push({ key: 'today', title: '今天', color: '#A78BFA', items: today.sort(byDue) })
  result.push({ key: 'tomorrow', title: '明天', color: '#2ED573', items: tomorrow.sort(byDue) })
  if (thisWeek.length) result.push({ key: 'week', title: '未来 7 天', color: '#FFA726', items: thisWeek.sort(byDue) })
  if (later.length) result.push({ key: 'later', title: '更晚', color: '#747D8C', items: later.sort(byDue) })
  if (unscheduled.length) {
    result.push({ key: 'unscheduled', title: '未设截止时间', color: '#6E768C', items: unscheduled.sort(byDue) })
  }
  return result
})
</script>

<template>
  <div class="schedule-wrap">
    <div class="schedule-inner">
      <div class="schedule-header">
        <div>
          <h1 class="schedule-title">日程时间线</h1>
          <p class="schedule-sub">按截止时间自动聚合所有象限的任务</p>
        </div>
        <button class="pill-btn primary" @click="$emit('newTask')">
          <Plus :size="15" />
          新建任务
        </button>
      </div>

      <div v-if="store.filteredTasks.value.length === 0" class="empty-box">
        <CalendarDays :size="36" />
        <p>当前没有符合条件的任务</p>
      </div>

      <div v-else class="sections">
        <section v-for="sec in sections" :key="sec.key" class="schedule-section">
          <div class="section-head">
            <span class="dot" :style="{ background: sec.color }" />
            <h3>{{ sec.title }}</h3>
            <span class="sec-count">{{ sec.items.length }}</span>
          </div>

          <div v-if="sec.items.length === 0" class="sec-empty">暂无安排</div>

          <div v-else class="sec-list">
            <article
              v-for="task in sec.items"
              :key="task.id"
              class="schedule-item"
              :class="{
                completed: task.isCompleted,
                selected: store.selectedTaskId.value === task.id,
              }"
              @click="store.selectedTaskId.value = task.id"
            >
              <button
                class="check-btn"
                :class="{ checked: task.isCompleted }"
                :style="{ '--q-color': QUADRANT_MAP[task.quadrant].color }"
                @click.stop="store.toggleTaskComplete(task.id)"
              >
                <Check v-if="task.isCompleted" :size="12" :stroke-width="3" />
              </button>

              <div class="item-main">
                <div class="item-title">{{ task.title }}</div>
                <div class="item-tags">
                  <span
                    class="q-pill"
                    :style="{
                      color: QUADRANT_MAP[task.quadrant].color,
                      background: `rgba(${QUADRANT_MAP[task.quadrant].rgb}, 0.14)`,
                    }"
                  >
                    {{ QUADRANT_MAP[task.quadrant].shortTag }} ·
                    {{ store.settings.value.quadrantNames[task.quadrant] }}
                  </span>
                  <span
                    v-if="task.dueDate"
                    class="due-pill"
                    :class="{ overdue: isTaskOverdue(task.dueDate, task.isCompleted) }"
                  >
                    <CalendarClock :size="11" />
                    {{ formatDueDate(task.dueDate) }}
                  </span>
                </div>
              </div>

              <div class="item-actions">
                <button
                  v-if="sec.key === 'overdue' && !task.isCompleted"
                  class="mini-action"
                  title="顺延到明天 18:00"
                  @click.stop="store.postponeTaskToTomorrow(task.id)"
                >
                  <ClockArrowUp :size="14" />
                  <span>明天</span>
                </button>
                <button
                  class="mini-icon-del"
                  title="删除任务"
                  @click.stop="store.deleteTask(task.id)"
                >
                  <Trash2 :size="14" />
                </button>
              </div>
            </article>
          </div>
        </section>
      </div>
    </div>
  </div>
</template>

<style scoped>
.schedule-wrap {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  padding: 20px;
}

.schedule-inner {
  max-width: 860px;
  margin: 0 auto;
}

.schedule-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 20px;
}

.schedule-title {
  margin: 0;
  font-size: 20px;
  font-weight: 700;
}

.schedule-sub {
  margin: 4px 0 0;
  font-size: 13px;
  color: var(--text-secondary);
}

.empty-box {
  padding: 64px 20px;
  text-align: center;
  color: var(--text-muted);
  background: var(--bg-card);
  border: 1px dashed var(--border-subtle);
  border-radius: 16px;
}

.sections {
  display: flex;
  flex-direction: column;
  gap: 18px;
}

.schedule-section {
  background: var(--bg-card);
  border: 1px solid var(--border-subtle);
  border-radius: 16px;
  padding: 14px 16px;
}

.section-head {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 10px;
}

.dot {
  width: 9px;
  height: 9px;
  border-radius: 50%;
}

.section-head h3 {
  margin: 0;
  font-size: 14px;
  font-weight: 650;
}

.sec-count {
  font-size: 12px;
  color: var(--text-muted);
  padding: 1px 7px;
  border-radius: 999px;
  background: var(--bg-pill);
}

.sec-empty {
  font-size: 12.5px;
  color: var(--text-muted);
  padding: 8px 4px;
}

.sec-list {
  display: flex;
  flex-direction: column;
  gap: 7px;
}

.schedule-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 10px 12px;
  border-radius: 12px;
  background: var(--bg-pill);
  border: 1px solid transparent;
  cursor: pointer;
  transition: all 0.14s ease;
}

.schedule-item:hover {
  background: var(--bg-card-hover);
  border-color: var(--border-subtle);
}

.schedule-item.selected {
  border-color: var(--accent-border);
  background: var(--accent-soft);
}

.schedule-item.completed {
  opacity: 0.55;
}

.check-btn {
  width: 18px;
  height: 18px;
  border-radius: 6px;
  border: 1.5px solid var(--border-strong);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}

.check-btn.checked {
  background: var(--q-color);
  border-color: var(--q-color);
  color: #fff;
}

.item-main {
  flex: 1;
  min-width: 0;
}

.item-title {
  font-size: 14px;
  font-weight: 500;
}

.schedule-item.completed .item-title {
  text-decoration: line-through;
  color: var(--text-muted);
}

.item-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  margin-top: 5px;
}

.q-pill,
.due-pill {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 2px 8px;
  border-radius: 6px;
  font-size: 11px;
  font-weight: 600;
}

.due-pill {
  background: var(--bg-input);
  color: var(--text-secondary);
}

.due-pill.overdue {
  background: var(--danger-soft);
  color: var(--danger);
}

.item-actions {
  display: flex;
  align-items: center;
  gap: 6px;
}

.mini-action {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 4px 9px;
  border-radius: 8px;
  font-size: 12px;
  background: var(--bg-input);
  border: 1px solid var(--border-subtle);
  color: var(--text-secondary);
}

.mini-action:hover {
  color: var(--text-primary);
  border-color: var(--border-strong);
}

.mini-icon-del {
  width: 28px;
  height: 28px;
  border-radius: 8px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  color: var(--text-muted);
}

.mini-icon-del:hover {
  color: var(--danger);
  background: var(--danger-soft);
}

@media (max-width: 640px) {
  .schedule-wrap {
    padding: 12px;
  }
  .schedule-header {
    flex-wrap: wrap;
    gap: 10px;
    margin-bottom: 14px;
  }
  .schedule-title {
    font-size: 18px;
  }
  .schedule-section {
    padding: 12px;
  }
  .schedule-item {
    flex-wrap: wrap;
    gap: 8px 10px;
    padding: 10px;
  }
  .item-actions {
    margin-left: auto;
  }
}
</style>
