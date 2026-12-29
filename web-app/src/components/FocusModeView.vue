<script setup lang="ts">
import { computed, onUnmounted, ref } from 'vue'
import {
  ArrowLeft,
  CalendarClock,
  Check,
  Pause,
  Play,
  Plus,
  RotateCcw,
  Sparkles,
} from 'lucide-vue-next'
import { QUADRANT_MAP, QUADRANTS } from '@/types/focus'
import { useFocusStore } from '@/stores/useFocusStore'
import { formatDueDate, isTaskOverdue } from '@/utils/quickTaskParser'

const store = useFocusStore()

const presets = [15, 25, 45]
const selectedMinutes = ref(25)
const remainingSeconds = ref(25 * 60)
const isRunning = ref(false)
const quickInput = ref('')
const activeFocusTaskId = ref<string | null>(null)

let timerHandle: number | null = null

const currentMeta = computed(() => QUADRANT_MAP[store.focusQuadrant.value])
const currentTasks = computed(() => store.tasksByQuadrant(store.focusQuadrant.value))
const activeTasks = computed(() => currentTasks.value.filter((t) => !t.isCompleted))
const activeFocusTask = computed(() =>
  activeTasks.value.find((t) => t.id === activeFocusTaskId.value) ?? activeTasks.value[0] ?? null,
)

const formattedTimer = computed(() => {
  const m = Math.floor(remainingSeconds.value / 60)
  const s = remainingSeconds.value % 60
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`
})

const progressRatio = computed(() => {
  const total = selectedMinutes.value * 60
  if (total === 0) return 0
  return 1 - remainingSeconds.value / total
})

const circleCircumference = 2 * Math.PI * 86
const strokeDashoffset = computed(() => circleCircumference * (1 - progressRatio.value))

function selectPreset(mins: number): void {
  stopTimer()
  selectedMinutes.value = mins
  remainingSeconds.value = mins * 60
}

function stopTimer(): void {
  if (timerHandle !== null) {
    window.clearInterval(timerHandle)
    timerHandle = null
  }
  isRunning.value = false
}

function toggleTimer(): void {
  if (isRunning.value) {
    stopTimer()
    return
  }
  isRunning.value = true
  timerHandle = window.setInterval(async () => {
    if (remainingSeconds.value > 1) {
      remainingSeconds.value -= 1
    } else {
      stopTimer()
      remainingSeconds.value = selectedMinutes.value * 60
      await store.recordFocusSession(
        store.focusQuadrant.value,
        selectedMinutes.value,
        activeFocusTask.value,
      )
    }
  }, 1000)
}

function resetTimer(): void {
  stopTimer()
  remainingSeconds.value = selectedMinutes.value * 60
}

async function addFocusedTask(): Promise<void> {
  if (!quickInput.value.trim()) return
  await store.addQuickTask(quickInput.value, store.focusQuadrant.value)
  quickInput.value = ''
}

onUnmounted(() => {
  stopTimer()
})
</script>

<template>
  <div
    class="focus-wrap"
    :style="{ '--q-color': currentMeta.color, '--q-rgb': currentMeta.rgb }"
  >
    <div class="focus-top">
      <button class="pill-btn" @click="store.activeView.value = 'matrix'">
        <ArrowLeft :size="14" />
        返回四象限
      </button>

      <div class="quadrant-switcher">
        <button
          v-for="(q, idx) in QUADRANTS"
          :key="q.key"
          class="q-switch-btn"
          :class="{ active: store.focusQuadrant.value === q.key }"
          :style="{ '--btn-color': q.color, '--btn-rgb': q.rgb }"
          @click="store.focusQuadrant.value = q.key"
        >
          <kbd>{{ idx + 1 }}</kbd>
          <span>{{ store.settings.value.quadrantNames[q.key] }}</span>
        </button>
      </div>

      <div class="today-stat">
        <Sparkles :size="14" />
        今日已专注 <strong>{{ store.stats.value.todayFocusMinutes }}</strong> 分钟
      </div>
    </div>

    <div class="focus-body">
      <div class="timer-card">
        <span class="focus-badge">
          {{ currentMeta.shortTag }} · {{ store.settings.value.quadrantNames[currentMeta.key] }}
        </span>

        <div class="ring-wrap">
          <svg class="ring-svg" viewBox="0 0 200 200">
            <circle class="ring-bg" cx="100" cy="100" r="86" />
            <circle
              class="ring-progress"
              cx="100"
              cy="100"
              r="86"
              :stroke-dasharray="circleCircumference"
              :stroke-dashoffset="strokeDashoffset"
            />
          </svg>
          <div class="ring-center">
            <div class="timer-digits">{{ formattedTimer }}</div>
            <div class="timer-target">
              {{ activeFocusTask ? activeFocusTask.title : '自由专注时段' }}
            </div>
          </div>
        </div>

        <div class="preset-row">
          <button
            v-for="m in presets"
            :key="m"
            class="preset-btn"
            :class="{ active: selectedMinutes === m }"
            @click="selectPreset(m)"
          >
            {{ m }} 分钟
          </button>
        </div>

        <div class="timer-controls">
          <button class="pill-btn primary lg" @click="toggleTimer">
            <Pause v-if="isRunning" :size="16" />
            <Play v-else :size="16" />
            {{ isRunning ? '暂停专注' : '开始专注' }}
          </button>
          <button class="icon-btn" title="重置计时器" @click="resetTimer">
            <RotateCcw :size="16" />
          </button>
        </div>
      </div>

      <div class="focus-tasks-card">
        <div class="ft-header">
          <h3>当前象限待办（{{ activeTasks.length }}）</h3>
          <span class="ft-hint">点击选中当前专注目标</span>
        </div>

        <form class="ft-quick" @submit.prevent="addFocusedTask">
          <Plus :size="15" class="quick-icon" />
          <input
            v-model="quickInput"
            type="text"
            placeholder="快速添加一条到当前象限..."
          />
        </form>

        <div class="ft-list">
          <div v-if="currentTasks.length === 0" class="ft-empty">
            该象限暂无任务，享受此刻的清净吧
          </div>

          <article
            v-for="task in currentTasks"
            :key="task.id"
            class="ft-item"
            :class="{
              completed: task.isCompleted,
              focused: activeFocusTask?.id === task.id && !task.isCompleted,
            }"
            @click="activeFocusTaskId = task.id"
            @dblclick="store.selectedTaskId.value = task.id"
          >
            <button
              class="check-btn"
              :class="{ checked: task.isCompleted }"
              @click.stop="store.toggleTaskComplete(task.id)"
            >
              <Check v-if="task.isCompleted" :size="12" :stroke-width="3" />
            </button>

            <div class="ft-main">
              <div class="ft-title">{{ task.title }}</div>
              <div v-if="task.dueDate" class="ft-due" :class="{ overdue: isTaskOverdue(task.dueDate, task.isCompleted) }">
                <CalendarClock :size="11" />
                {{ formatDueDate(task.dueDate) }}
              </div>
            </div>

            <button class="pill-btn sm" @click.stop="store.selectedTaskId.value = task.id">
              详情
            </button>
          </article>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.focus-wrap {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  padding: 18px 22px;
  gap: 18px;
  overflow-y: auto;
}

.focus-top {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 12px;
}

.quadrant-switcher {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.q-switch-btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 32px;
  padding: 0 11px;
  border-radius: 999px;
  font-size: 12.5px;
  background: var(--bg-pill);
  border: 1px solid var(--border-subtle);
  color: var(--text-secondary);
  transition: all 0.14s ease;
}

.q-switch-btn.active {
  color: var(--btn-color);
  background: rgba(var(--btn-rgb), 0.14);
  border-color: rgba(var(--btn-rgb), 0.45);
  font-weight: 600;
}

.today-stat {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 13px;
  color: var(--text-secondary);
}

.today-stat strong {
  color: var(--accent);
}

.focus-body {
  flex: 1;
  min-height: 0;
  display: grid;
  grid-template-columns: 360px minmax(0, 1fr);
  gap: 18px;
  max-width: 1120px;
  width: 100%;
  margin: 0 auto;
}

.timer-card,
.focus-tasks-card {
  background: var(--bg-card);
  backdrop-filter: blur(18px);
  border: 1px solid var(--border-subtle);
  border-radius: 18px;
  padding: 20px;
  display: flex;
  flex-direction: column;
}

.timer-card {
  align-items: center;
  justify-content: center;
  gap: 18px;
}

.focus-badge {
  padding: 4px 12px;
  border-radius: 999px;
  font-size: 12px;
  font-weight: 600;
  color: var(--q-color);
  background: rgba(var(--q-rgb), 0.14);
  border: 1px solid rgba(var(--q-rgb), 0.35);
}

.ring-wrap {
  position: relative;
  width: 210px;
  height: 210px;
}

.ring-svg {
  width: 100%;
  height: 100%;
  transform: rotate(-90deg);
}

.ring-bg {
  fill: none;
  stroke: var(--border-subtle);
  stroke-width: 8;
}

.ring-progress {
  fill: none;
  stroke: var(--q-color);
  stroke-width: 8;
  stroke-linecap: round;
  transition: stroke-dashoffset 0.4s linear;
}

.ring-center {
  position: absolute;
  inset: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 24px;
  text-align: center;
}

.timer-digits {
  font-size: 38px;
  font-weight: 700;
  font-variant-numeric: tabular-nums;
  letter-spacing: -0.02em;
}

.timer-target {
  margin-top: 6px;
  font-size: 12px;
  color: var(--text-secondary);
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}

.preset-row {
  display: flex;
  gap: 8px;
}

.preset-btn {
  padding: 5px 12px;
  border-radius: 999px;
  font-size: 12.5px;
  background: var(--bg-pill);
  border: 1px solid var(--border-subtle);
  color: var(--text-secondary);
}

.preset-btn.active {
  background: rgba(var(--q-rgb), 0.15);
  border-color: rgba(var(--q-rgb), 0.45);
  color: var(--q-color);
  font-weight: 600;
}

.timer-controls {
  display: flex;
  align-items: center;
  gap: 10px;
}

.pill-btn.lg {
  height: 40px;
  padding: 0 22px;
  font-size: 14px;
}

.pill-btn.sm {
  height: 26px;
  padding: 0 10px;
  font-size: 12px;
}

.focus-tasks-card {
  min-height: 0;
}

.ft-header {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  margin-bottom: 12px;
}

.ft-header h3 {
  margin: 0;
  font-size: 15px;
}

.ft-hint {
  font-size: 12px;
  color: var(--text-muted);
}

.ft-quick {
  display: flex;
  align-items: center;
  gap: 8px;
  height: 38px;
  padding: 0 12px;
  border-radius: 10px;
  background: var(--bg-input);
  border: 1px solid var(--border-subtle);
  margin-bottom: 12px;
}

.ft-quick input {
  flex: 1;
  border: none;
  background: transparent;
  outline: none;
  font-size: 13.5px;
}

.quick-icon {
  color: var(--q-color);
}

.ft-list {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.ft-empty {
  text-align: center;
  padding: 40px 16px;
  font-size: 13px;
  color: var(--text-muted);
}

.ft-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 11px 13px;
  border-radius: 12px;
  background: var(--bg-pill);
  border: 1px solid transparent;
  cursor: pointer;
}

.ft-item.focused {
  background: rgba(var(--q-rgb), 0.12);
  border-color: rgba(var(--q-rgb), 0.45);
}

.ft-item.completed {
  opacity: 0.52;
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

.ft-main {
  flex: 1;
  min-width: 0;
}

.ft-title {
  font-size: 14px;
  font-weight: 500;
}

.ft-item.completed .ft-title {
  text-decoration: line-through;
}

.ft-due {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  margin-top: 4px;
  font-size: 11.5px;
  color: var(--text-secondary);
}

.ft-due.overdue {
  color: var(--danger);
}

@media (max-width: 860px) {
  .focus-body {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 640px) {
  .focus-wrap {
    padding: 12px;
    gap: 14px;
  }
  .quadrant-switcher {
    width: 100%;
    display: grid;
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
  .q-switch-btn {
    justify-content: center;
    padding: 0 8px;
    font-size: 12px;
  }
  .q-switch-btn kbd {
    display: none;
  }
  .ring-wrap {
    width: 184px;
    height: 184px;
  }
  .timer-digits {
    font-size: 32px;
  }
  .timer-card,
  .focus-tasks-card {
    padding: 16px;
  }
  .ft-header {
    flex-wrap: wrap;
    gap: 4px;
  }
}
</style>
