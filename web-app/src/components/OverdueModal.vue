<script setup lang="ts">
import { AlertTriangle, Check, Clock, ClockArrowUp, X } from 'lucide-vue-next'
import { QUADRANT_MAP } from '@/types/focus'
import { useFocusStore } from '@/stores/useFocusStore'
import { formatDueDate } from '@/utils/quickTaskParser'

const store = useFocusStore()

function snoozeAll(): void {
  for (const t of store.overdueTasks.value) {
    store.snoozeOverdueTask(t.id, 1)
  }
  store.overdueModalOpen.value = false
  store.showToast('已延后 1 小时提醒')
}
</script>

<template>
  <div
    v-if="store.overdueModalOpen.value && store.overdueTasks.value.length > 0"
    class="modal-backdrop"
    @click="store.overdueModalOpen.value = false"
  >
    <div class="modal-card overdue-card" role="dialog" aria-modal="true" aria-label="逾期任务提醒" @click.stop>
      <header class="modal-head">
        <div class="head-title">
          <AlertTriangle :size="18" class="warn-icon" />
          <h3>逾期任务提醒（{{ store.overdueTasks.value.length }}）</h3>
        </div>
        <button class="icon-btn" aria-label="关闭提醒" @click="store.overdueModalOpen.value = false">
          <X :size="16" />
        </button>
      </header>

      <div class="overdue-list">
        <article v-for="task in store.overdueTasks.value" :key="task.id" class="overdue-row">
          <div class="overdue-info">
            <div class="overdue-title">{{ task.title }}</div>
            <div class="overdue-meta">
              <span :style="{ color: QUADRANT_MAP[task.quadrant].color }">
                {{ QUADRANT_MAP[task.quadrant].shortTag }} ·
                {{ store.settings.value.quadrantNames[task.quadrant] }}
              </span>
              <span>原定 {{ formatDueDate(task.dueDate) }}</span>
            </div>
          </div>

          <div class="overdue-actions">
            <button
              class="mini-pill"
              title="顺延到明天 18:00"
              @click="store.postponeTaskToTomorrow(task.id)"
            >
              <ClockArrowUp :size="13" />
              明天
            </button>
            <button
              class="mini-pill success"
              title="标记完成"
              @click="store.toggleTaskComplete(task.id)"
            >
              <Check :size="13" />
              完成
            </button>
          </div>
        </article>
      </div>

      <footer class="modal-foot">
        <button class="pill-btn" @click="snoozeAll">
          <Clock :size="14" />
          1 小时后再提醒
        </button>
        <button class="pill-btn primary" @click="store.overdueModalOpen.value = false">
          知道了
        </button>
      </footer>
    </div>
  </div>
</template>

<style scoped>
.overdue-card {
  max-width: 520px;
}

.modal-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 15px 18px;
  border-bottom: 1px solid var(--border-subtle);
}

.head-title {
  display: flex;
  align-items: center;
  gap: 8px;
}

.head-title h3 {
  margin: 0;
  font-size: 16px;
}

.warn-icon {
  color: var(--danger);
}

.overdue-list {
  padding: 14px 18px;
  display: flex;
  flex-direction: column;
  gap: 8px;
  max-height: 50vh;
  overflow-y: auto;
}

.overdue-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 10px 12px;
  border-radius: 12px;
  background: var(--bg-pill);
  border-left: 3px solid var(--danger);
}

.overdue-info {
  min-width: 0;
}

.overdue-title {
  font-size: 13.5px;
  font-weight: 600;
}

.overdue-meta {
  display: flex;
  gap: 10px;
  margin-top: 4px;
  font-size: 11.5px;
  color: var(--text-muted);
}

.overdue-actions {
  display: flex;
  gap: 6px;
  flex-shrink: 0;
}

.mini-pill {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 5px 9px;
  border-radius: 8px;
  font-size: 12px;
  background: var(--bg-input);
  border: 1px solid var(--border-subtle);
}

.mini-pill.success {
  color: var(--success);
  border-color: rgba(46, 213, 115, 0.35);
}

.modal-foot {
  display: flex;
  justify-content: flex-end;
  gap: 10px;
  padding: 14px 18px;
  border-top: 1px solid var(--border-subtle);
}

@media (max-width: 480px) {
  .overdue-row {
    flex-direction: column;
    align-items: flex-start;
  }
  .overdue-actions {
    align-self: flex-end;
  }
}
</style>
