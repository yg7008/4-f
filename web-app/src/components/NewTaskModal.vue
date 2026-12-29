<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { CalendarClock, X } from 'lucide-vue-next'
import type { QuadrantKey } from '@/types/focus'
import { QUADRANTS } from '@/types/focus'
import { useFocusStore } from '@/stores/useFocusStore'
import { parseQuickTask } from '@/utils/quickTaskParser'

const props = defineProps<{
  open: boolean
  defaultQuadrant?: QuadrantKey | null
}>()

const emit = defineEmits<{
  close: []
}>()

const store = useFocusStore()

const title = ref('')
const notes = ref('')
const quadrant = ref<QuadrantKey>('urgentImportant')
const manualDue = ref('')

const parsed = computed(() => parseQuickTask(title.value))

watch(
  () => props.open,
  (isOpen) => {
    if (isOpen) {
      title.value = ''
      notes.value = ''
      manualDue.value = ''
      quadrant.value =
        props.defaultQuadrant ??
        (store.activeView.value === 'focus' ? store.focusQuadrant.value : 'urgentImportant')
    }
  },
)

async function submit(): Promise<void> {
  if (!title.value.trim()) return
  let dueIso: string | null = null
  let finalTitle = title.value.trim()

  if (manualDue.value) {
    const d = new Date(manualDue.value)
    if (!Number.isNaN(d.getTime())) {
      dueIso = d.toISOString()
    }
  } else if (parsed.value.dueDate) {
    dueIso = parsed.value.dueDate.toISOString()
    finalTitle = parsed.value.title
  }

  const created = await store.addTaskDirect({
    title: finalTitle,
    quadrant: quadrant.value,
    notes: notes.value,
    dueDate: dueIso,
  })

  if (created) {
    emit('close')
  }
}
</script>

<template>
  <div v-if="open" class="modal-backdrop" @click="emit('close')">
    <form class="modal-card new-task-card" role="dialog" aria-modal="true" aria-label="新建任务" @click.stop @submit.prevent="submit">
      <header class="modal-head">
        <h3>新建任务</h3>
        <button type="button" class="icon-btn" aria-label="关闭弹窗" @click="emit('close')">
          <X :size="16" />
        </button>
      </header>

      <div class="modal-body">
        <div class="field">
          <label>任务内容（支持输入「明天 18:00 交报告」自动识别时间）</label>
          <input
            v-model="title"
            type="text"
            class="input"
            placeholder="例如：明天 14:00 评审四象限网页端"
            autofocus
          />
          <span v-if="!manualDue && parsed.datePreview" class="parsed-tag">
            <CalendarClock :size="12" />
            已识别截止时间：{{ parsed.datePreview }}
          </span>
        </div>

        <div class="field">
          <label>选择象限</label>
          <div class="q-grid">
            <button
              v-for="q in QUADRANTS"
              :key="q.key"
              type="button"
              class="q-btn"
              :class="{ active: quadrant === q.key }"
              :style="{ '--q-color': q.color, '--q-rgb': q.rgb }"
              @click="quadrant = q.key"
            >
              <span class="dot" />
              {{ q.shortTag }} · {{ store.settings.value.quadrantNames[q.key] }}
            </button>
          </div>
        </div>

        <div class="field">
          <label>截止时间（可选，留空则使用智能识别）</label>
          <input v-model="manualDue" type="datetime-local" class="input" />
        </div>

        <div class="field">
          <label>备注（可选）</label>
          <textarea
            v-model="notes"
            rows="3"
            class="textarea"
            placeholder="补充任务背景或检查清单..."
          />
        </div>
      </div>

      <footer class="modal-foot">
        <button type="button" class="pill-btn" @click="emit('close')">取消</button>
        <button type="submit" class="pill-btn primary">创建任务</button>
      </footer>
    </form>
  </div>
</template>

<style scoped>
.new-task-card {
  max-width: 500px;
}

.modal-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 16px 18px;
  border-bottom: 1px solid var(--border-subtle);
}

.modal-head h3 {
  margin: 0;
  font-size: 16px;
}

.modal-body {
  padding: 16px 18px;
  display: flex;
  flex-direction: column;
  gap: 14px;
}

.field {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.field label {
  font-size: 12px;
  font-weight: 600;
  color: var(--text-secondary);
}

.input,
.textarea {
  width: 100%;
  padding: 10px 12px;
  border-radius: 10px;
  background: var(--bg-input);
  border: 1px solid var(--border-subtle);
  font-size: 13.5px;
  outline: none;
}

.input:focus,
.textarea:focus {
  border-color: var(--accent-border);
}

.parsed-tag {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  align-self: flex-start;
  padding: 3px 9px;
  border-radius: 999px;
  font-size: 11.5px;
  color: var(--accent);
  background: var(--accent-soft);
}

.q-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 8px;
}

.q-btn {
  display: flex;
  align-items: center;
  gap: 7px;
  padding: 9px 10px;
  border-radius: 10px;
  font-size: 12.5px;
  background: var(--bg-pill);
  border: 1px solid var(--border-subtle);
  color: var(--text-secondary);
}

.q-btn.active {
  color: var(--q-color);
  background: rgba(var(--q-rgb), 0.14);
  border-color: rgba(var(--q-rgb), 0.45);
  font-weight: 600;
}

.dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--q-color);
}

.modal-foot {
  display: flex;
  justify-content: flex-end;
  gap: 10px;
  padding: 14px 18px;
  border-top: 1px solid var(--border-subtle);
}

@media (max-width: 440px) {
  .q-grid {
    grid-template-columns: 1fr;
  }
}
</style>
