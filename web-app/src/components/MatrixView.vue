<script setup lang="ts">
import { computed } from 'vue'
import { AlertTriangle, ArrowLeft, ChevronRight } from 'lucide-vue-next'
import type { QuadrantKey } from '@/types/focus'
import { QUADRANT_MAP, QUADRANTS } from '@/types/focus'
import { useFocusStore } from '@/stores/useFocusStore'
import { formatDueDate, isTaskOverdue } from '@/utils/quickTaskParser'
import QuadrantCard from '@/components/QuadrantCard.vue'

const store = useFocusStore()

const selectedMeta = computed(() =>
  store.mobileMatrixQuadrant.value ? QUADRANT_MAP[store.mobileMatrixQuadrant.value] : null,
)

function getQuadrantSummary(key: QuadrantKey) {
  const all = store.tasksByQuadrant(key)
  const active = all.filter((t) => !t.isCompleted)
  const overdue = active.filter((t) => isTaskOverdue(t.dueDate, t.isCompleted)).length
  return {
    activeCount: active.length,
    overdueCount: overdue,
    preview: active.slice(0, 4),
    moreCount: Math.max(0, active.length - 4),
  }
}

function openQuadrant(key: QuadrantKey): void {
  store.mobileMatrixQuadrant.value = key
}

function backToOverview(): void {
  store.mobileMatrixQuadrant.value = null
}
</script>

<template>
  <!-- 桌面端：带轻轴线语义的 2x2 决策矩阵 -->
  <div class="matrix-desktop-wrap">
    <div class="axis-cols" aria-hidden="true">
      <span class="axis-spacer" />
      <span class="axis-label">紧急</span>
      <span class="axis-label">不紧急</span>
    </div>

    <div class="matrix-desktop-body">
      <div class="axis-rows" aria-hidden="true">
        <span class="axis-label vertical">重要</span>
        <span class="axis-label vertical muted">不重要</span>
      </div>

      <div class="matrix-desktop">
        <QuadrantCard v-for="meta in QUADRANTS" :key="meta.key" :meta="meta" />
      </div>
    </div>
  </div>

  <!-- 移动端：第一层极简 2x2 矩阵总览 -> 第二层单象限完整列表 -->
  <div class="matrix-mobile">
    <template v-if="!selectedMeta">
      <div class="mobile-axis-top" aria-hidden="true">
        <span>紧急</span>
        <span>不紧急</span>
      </div>

      <div class="mobile-overview-grid">
        <button
          v-for="meta in QUADRANTS"
          :key="meta.key"
          type="button"
          class="overview-card"
          :class="{
            'is-muted':
              meta.key === 'notUrgentNotImportant' ||
              getQuadrantSummary(meta.key).activeCount === 0,
          }"
          :style="{ '--q-color': meta.color, '--q-rgb': meta.rgb }"
          @click="openQuadrant(meta.key)"
        >
          <div class="ov-head">
            <div class="ov-title-row">
              <span class="ov-dot-lg" />
              <h2 class="ov-title">{{ store.settings.value.quadrantNames[meta.key] }}</h2>
            </div>

            <div class="ov-right">
              <span
                v-if="getQuadrantSummary(meta.key).overdueCount > 0"
                class="ov-overdue"
                title="逾期任务数"
              >
                <AlertTriangle :size="11" />
                {{ getQuadrantSummary(meta.key).overdueCount }}
              </span>
              <span class="ov-count">{{ getQuadrantSummary(meta.key).activeCount }}</span>
              <ChevronRight :size="14" class="ov-chevron" />
            </div>
          </div>

          <span class="ov-hint">{{ meta.actionHint }}</span>

          <div class="ov-preview">
            <template v-if="getQuadrantSummary(meta.key).preview.length > 0">
              <div
                v-for="task in getQuadrantSummary(meta.key).preview"
                :key="task.id"
                class="ov-task-row"
                :class="{ overdue: isTaskOverdue(task.dueDate, task.isCompleted) }"
              >
                <span class="ov-bullet" />
                <div class="ov-task-main">
                  <span class="ov-task-text">{{ task.title }}</span>
                  <span v-if="task.dueDate" class="ov-task-due">
                    {{ formatDueDate(task.dueDate) }}
                  </span>
                </div>
              </div>
              <div v-if="getQuadrantSummary(meta.key).moreCount > 0" class="ov-more">
                +{{ getQuadrantSummary(meta.key).moreCount }} 项更多
              </div>
            </template>
            <div v-else class="ov-empty">暂无待办</div>
          </div>
        </button>
      </div>
    </template>

    <div v-else class="mobile-detail">
      <div class="detail-bar">
        <button type="button" class="pill-btn back-btn" @click="backToOverview">
          <ArrowLeft :size="14" />
          <span>四象限</span>
        </button>

        <div class="detail-q-tabs">
          <button
            v-for="q in QUADRANTS"
            :key="q.key"
            type="button"
            class="detail-q-pill"
            :class="{ active: selectedMeta.key === q.key }"
            :style="{ '--q-color': q.color, '--q-rgb': q.rgb }"
            @click="openQuadrant(q.key)"
          >
            {{ q.shortTag }}
          </button>
        </div>
      </div>

      <QuadrantCard :meta="selectedMeta" class="detail-card" />
    </div>
  </div>
</template>

<style scoped>
.matrix-desktop-wrap {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  padding: 10px 16px 16px 10px;
  gap: 6px;
}

.axis-cols {
  display: grid;
  grid-template-columns: 20px repeat(2, minmax(0, 1fr));
  gap: 12px;
  padding: 0 2px;
}

.axis-spacer {
  display: block;
}

.axis-label {
  text-align: center;
  font-size: 11px;
  font-weight: 600;
  letter-spacing: 0.08em;
  color: var(--text-muted);
  user-select: none;
}

.matrix-desktop-body {
  flex: 1;
  min-height: 0;
  display: flex;
  gap: 6px;
}

.axis-rows {
  width: 20px;
  display: grid;
  grid-template-rows: repeat(2, minmax(0, 1fr));
  gap: 12px;
  flex-shrink: 0;
}

.axis-label.vertical {
  display: flex;
  align-items: center;
  justify-content: center;
  writing-mode: vertical-rl;
  letter-spacing: 0.18em;
}

.axis-label.muted {
  opacity: 0.65;
}

.matrix-desktop {
  flex: 1;
  min-height: 0;
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  grid-template-rows: repeat(2, minmax(0, 1fr));
  gap: 12px;
}

.matrix-mobile {
  display: none;
}

@media (max-width: 900px) {
  .matrix-desktop-wrap {
    display: none;
  }

  .matrix-mobile {
    flex: 1;
    min-height: 0;
    display: flex;
    flex-direction: column;
    overflow: hidden;
  }

  .mobile-axis-top {
    display: grid;
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 10px;
    padding: 10px 12px 2px;
    text-align: center;
    font-size: 11px;
    font-weight: 600;
    letter-spacing: 0.08em;
    color: var(--text-muted);
    flex-shrink: 0;
  }

  .mobile-overview-grid {
    flex: 1;
    min-height: 0;
    display: grid;
    grid-template-columns: repeat(2, minmax(0, 1fr));
    grid-template-rows: repeat(2, minmax(0, 1fr));
    gap: 10px;
    padding: 6px 12px 12px;
  }

  .overview-card {
    display: flex;
    flex-direction: column;
    align-items: stretch;
    text-align: left;
    min-width: 0;
    min-height: 0;
    padding: 14px 12px 12px;
    border-radius: 14px;
    background: var(--bg-card);
    border: 1px solid var(--border-subtle);
    transition: transform 0.14s ease, border-color 0.14s ease, background-color 0.14s ease;
    overflow: hidden;
  }

  .overview-card.is-muted {
    opacity: 0.72;
  }

  .overview-card:active {
    transform: scale(0.985);
    border-color: rgba(var(--q-rgb), 0.5);
    background: var(--bg-card-hover);
  }

  .ov-head {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 6px;
  }

  .ov-title-row {
    display: flex;
    align-items: center;
    gap: 7px;
    min-width: 0;
  }

  .ov-dot-lg {
    width: 8px;
    height: 8px;
    border-radius: 50%;
    background: var(--q-color);
    flex-shrink: 0;
  }

  .ov-title {
    margin: 0;
    font-size: 14px;
    font-weight: 650;
    line-height: 1.25;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  .ov-right {
    display: flex;
    align-items: center;
    gap: 4px;
    flex-shrink: 0;
  }

  .ov-overdue {
    display: inline-flex;
    align-items: center;
    gap: 2px;
    padding: 1px 5px;
    border-radius: 6px;
    font-size: 11px;
    font-weight: 600;
    color: var(--danger);
    background: var(--danger-soft);
  }

  .ov-count {
    font-size: 13px;
    font-weight: 600;
    font-variant-numeric: tabular-nums;
    color: var(--text-secondary);
  }

  .ov-chevron {
    color: var(--text-muted);
    opacity: 0.65;
  }

  .ov-hint {
    margin-top: 3px;
    padding-left: 15px;
    font-size: 11px;
    color: var(--text-muted);
  }

  .ov-preview {
    flex: 1;
    min-height: 0;
    margin-top: 12px;
    padding-top: 10px;
    border-top: 1px solid var(--border-hairline);
    display: flex;
    flex-direction: column;
    overflow: hidden;
  }

  .ov-task-row {
    display: flex;
    align-items: flex-start;
    gap: 7px;
    padding: 6px 0;
    border-bottom: 1px solid var(--border-hairline);
    min-width: 0;
  }

  .ov-task-row:last-of-type {
    border-bottom-color: transparent;
  }

  .ov-bullet {
    width: 5px;
    height: 5px;
    margin-top: 6px;
    border-radius: 50%;
    background: rgba(var(--q-rgb), 0.75);
    flex-shrink: 0;
  }

  .ov-task-main {
    flex: 1;
    min-width: 0;
    display: flex;
    flex-direction: column;
    gap: 2px;
  }

  .ov-task-text {
    font-size: 12.5px;
    font-weight: 450;
    color: var(--text-primary);
    line-height: 1.35;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }

  .ov-task-due {
    font-size: 11px;
    color: var(--text-muted);
  }

  .ov-task-row.overdue .ov-task-due {
    color: var(--danger);
  }

  .ov-more {
    margin-top: 4px;
    padding-left: 12px;
    font-size: 11px;
    color: var(--text-muted);
  }

  .ov-empty {
    flex: 1;
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 12px;
    color: var(--text-muted);
  }

  .mobile-detail {
    flex: 1;
    min-height: 0;
    display: flex;
    flex-direction: column;
    gap: 10px;
    padding: 10px 12px 12px;
  }

  .detail-bar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    flex-shrink: 0;
  }

  .back-btn {
    height: 32px;
    padding: 0 11px;
    font-size: 12.5px;
    border-radius: 9px;
  }

  .detail-q-tabs {
    display: flex;
    align-items: center;
    gap: 5px;
  }

  .detail-q-pill {
    height: 30px;
    padding: 0 10px;
    border-radius: 9px;
    font-size: 12px;
    font-weight: 600;
    color: var(--text-secondary);
    background: var(--bg-pill);
    border: 1px solid var(--border-subtle);
  }

  .detail-q-pill.active {
    color: var(--q-color);
    background: rgba(var(--q-rgb), 0.14);
    border-color: rgba(var(--q-rgb), 0.4);
  }

  .detail-card {
    flex: 1;
    min-height: 0;
  }
}
</style>
