<script setup lang="ts">
import { computed, onUnmounted, ref, watch } from 'vue'
import {
  CalendarClock,
  Check,
  Download,
  Image as ImageIcon,
  Paperclip,
  Trash2,
  Upload,
  X,
} from 'lucide-vue-next'
import type { QuadrantKey, StoredMedia } from '@/types/focus'
import { QUADRANTS } from '@/types/focus'
import { useFocusStore } from '@/stores/useFocusStore'
import { formatFileSize, toDatetimeLocalValue } from '@/utils/quickTaskParser'

const store = useFocusStore()

const titleDraft = ref('')
const notesDraft = ref('')
const dueDraft = ref('')
const mediaItems = ref<StoredMedia[]>([])
const imageUrls = ref<Record<string, string>>({})
const lightboxUrl = ref<string | null>(null)
const lightboxName = ref('')

const imageInputRef = ref<HTMLInputElement | null>(null)
const fileInputRef = ref<HTMLInputElement | null>(null)

const task = computed(() => store.selectedTask.value)
const images = computed(() => mediaItems.value.filter((m) => m.kind === 'image'))
const files = computed(() => mediaItems.value.filter((m) => m.kind === 'file'))

function revokeAllUrls(): void {
  for (const url of Object.values(imageUrls.value)) {
    URL.revokeObjectURL(url)
  }
  imageUrls.value = {}
}

async function refreshMedia(taskId: string): Promise<void> {
  revokeAllUrls()
  const list = await store.loadTaskMedia(taskId)
  mediaItems.value = list
  const nextUrls: Record<string, string> = {}
  for (const item of list) {
    if (item.kind === 'image') {
      nextUrls[item.id] = URL.createObjectURL(item.blob)
    }
  }
  imageUrls.value = nextUrls
}

watch(
  task,
  async (current, prev) => {
    if (!current) {
      revokeAllUrls()
      mediaItems.value = []
      return
    }
    titleDraft.value = current.title
    notesDraft.value = current.notes
    dueDraft.value = toDatetimeLocalValue(current.dueDate)
    if (current.id !== prev?.id || current.imageIds.length !== prev?.imageIds.length || current.attachmentIds.length !== prev?.attachmentIds.length) {
      await refreshMedia(current.id)
    }
  },
  { immediate: true },
)

onUnmounted(() => {
  revokeAllUrls()
})

async function commitTitle(): Promise<void> {
  if (!task.value) return
  const cleaned = titleDraft.value.trim()
  if (!cleaned) {
    titleDraft.value = task.value.title
    return
  }
  if (cleaned !== task.value.title) {
    await store.updateTask(task.value.id, { title: cleaned })
  }
}

async function commitNotes(): Promise<void> {
  if (!task.value) return
  if (notesDraft.value !== task.value.notes) {
    await store.updateTask(task.value.id, { notes: notesDraft.value })
  }
}

async function commitDueDate(): Promise<void> {
  if (!task.value) return
  if (!dueDraft.value) {
    await store.updateTask(task.value.id, { dueDate: null })
    return
  }
  const d = new Date(dueDraft.value)
  if (!Number.isNaN(d.getTime())) {
    await store.updateTask(task.value.id, { dueDate: d.toISOString() })
  }
}

async function setQuickDue(daysOffset: number | null): Promise<void> {
  if (!task.value) return
  if (daysOffset === null) {
    dueDraft.value = ''
    await store.updateTask(task.value.id, { dueDate: null })
    return
  }
  const now = new Date()
  const target = new Date(now.getFullYear(), now.getMonth(), now.getDate() + daysOffset, 18, 0, 0)
  dueDraft.value = toDatetimeLocalValue(target.toISOString())
  await store.updateTask(task.value.id, { dueDate: target.toISOString() })
}

async function changeQuadrant(q: QuadrantKey): Promise<void> {
  if (!task.value) return
  await store.moveTask(task.value.id, q)
}

async function onPickImages(e: Event): Promise<void> {
  const input = e.target as HTMLInputElement
  if (!task.value || !input.files?.length) return
  await store.addMediaToTask(task.value.id, input.files, 'image')
  input.value = ''
}

async function onPickFiles(e: Event): Promise<void> {
  const input = e.target as HTMLInputElement
  if (!task.value || !input.files?.length) return
  await store.addMediaToTask(task.value.id, input.files, 'file')
  input.value = ''
}

async function removeMedia(media: StoredMedia): Promise<void> {
  if (!task.value) return
  await store.removeMediaFromTask(task.value.id, media.id, media.kind)
}

function downloadMedia(media: StoredMedia): void {
  const url = URL.createObjectURL(media.blob)
  const a = document.createElement('a')
  a.href = url
  a.download = media.name
  a.click()
  window.setTimeout(() => URL.revokeObjectURL(url), 1000)
}

function openLightbox(media: StoredMedia): void {
  const url = imageUrls.value[media.id]
  if (!url) return
  lightboxUrl.value = url
  lightboxName.value = media.name
}
</script>

<template>
  <aside v-if="task" class="drawer">
    <header class="drawer-header">
      <button
        class="pill-btn"
        :class="{ active: task.isCompleted }"
        @click="store.toggleTaskComplete(task.id)"
      >
        <Check :size="14" />
        {{ task.isCompleted ? '已完成' : '标记完成' }}
      </button>

      <div class="drawer-header-actions">
        <button
          class="icon-btn danger-hover"
          title="删除任务"
          @click="store.deleteTask(task.id)"
        >
          <Trash2 :size="15" />
        </button>
        <button
          class="icon-btn"
          title="关闭抽屉"
          @click="store.selectedTaskId.value = null"
        >
          <X :size="16" />
        </button>
      </div>
    </header>

    <div class="drawer-body">
      <div class="field">
        <label class="field-label">任务标题</label>
        <input
          v-model="titleDraft"
          type="text"
          class="field-input title-field"
          @blur="commitTitle"
          @keydown.enter="commitTitle"
        />
      </div>

      <div class="field">
        <label class="field-label">所属象限</label>
        <div class="quadrant-grid">
          <button
            v-for="q in QUADRANTS"
            :key="q.key"
            class="q-choice"
            :class="{ active: task.quadrant === q.key }"
            :style="{ '--q-color': q.color, '--q-rgb': q.rgb }"
            @click="changeQuadrant(q.key)"
          >
            <span class="q-dot" />
            <span>{{ q.shortTag }} · {{ store.settings.value.quadrantNames[q.key] }}</span>
          </button>
        </div>
      </div>

      <div class="field">
        <label class="field-label">
          <CalendarClock :size="13" />
          截止时间
        </label>
        <input
          v-model="dueDraft"
          type="datetime-local"
          class="field-input"
          @change="commitDueDate"
        />
        <div class="quick-dates">
          <button class="chip-btn" @click="setQuickDue(0)">今天 18:00</button>
          <button class="chip-btn" @click="setQuickDue(1)">明天 18:00</button>
          <button class="chip-btn" @click="setQuickDue(7)">下周</button>
          <button v-if="task.dueDate" class="chip-btn" @click="setQuickDue(null)">清除</button>
        </div>
      </div>

      <div class="field">
        <label class="field-label">备注</label>
        <textarea
          v-model="notesDraft"
          rows="5"
          class="field-textarea"
          placeholder="记录详细步骤、上下文链接或要点..."
          @blur="commitNotes"
        />
      </div>

      <div class="field">
        <div class="field-head">
          <label class="field-label">
            <ImageIcon :size="13" />
            本地图片（{{ images.length }}）
          </label>
          <button class="chip-btn" @click="imageInputRef?.click()">
            <Upload :size="12" />
            添加图片
          </button>
          <input
            ref="imageInputRef"
            type="file"
            accept="image/*"
            multiple
            hidden
            @change="onPickImages"
          />
        </div>

        <div v-if="images.length > 0" class="image-grid">
          <div v-for="img in images" :key="img.id" class="image-thumb-wrap">
            <img
              :src="imageUrls[img.id]"
              :alt="img.name"
              class="image-thumb"
              @click="openLightbox(img)"
            />
            <button class="thumb-del" title="移除图片" @click="removeMedia(img)">
              <X :size="12" />
            </button>
          </div>
        </div>
      </div>

      <div class="field">
        <div class="field-head">
          <label class="field-label">
            <Paperclip :size="13" />
            本地附件（{{ files.length }}）
          </label>
          <button class="chip-btn" @click="fileInputRef?.click()">
            <Upload :size="12" />
            添加文件
          </button>
          <input
            ref="fileInputRef"
            type="file"
            multiple
            hidden
            @change="onPickFiles"
          />
        </div>

        <div v-if="files.length > 0" class="file-list">
          <div v-for="file in files" :key="file.id" class="file-row">
            <div class="file-info">
              <span class="file-name">{{ file.name }}</span>
              <span class="file-size">{{ formatFileSize(file.size) }}</span>
            </div>
            <div class="file-actions">
              <button class="mini-icon" title="下载到本地" @click="downloadMedia(file)">
                <Download :size="14" />
              </button>
              <button class="mini-icon del" title="移除附件" @click="removeMedia(file)">
                <Trash2 :size="14" />
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>

    <div v-if="lightboxUrl" class="modal-backdrop" @click="lightboxUrl = null">
      <div class="lightbox-wrap" @click.stop>
        <img :src="lightboxUrl" :alt="lightboxName" class="lightbox-img" />
        <div class="lightbox-bar">
          <span>{{ lightboxName }}</span>
          <button class="pill-btn" @click="lightboxUrl = null">关闭</button>
        </div>
      </div>
    </div>
  </aside>
</template>

<style scoped>
.drawer {
  width: 390px;
  max-width: 100vw;
  flex-shrink: 0;
  display: flex;
  flex-direction: column;
  background: var(--bg-elevated);
  backdrop-filter: blur(22px);
  border-left: 1px solid var(--border-subtle);
  z-index: 15;
}

.drawer-header {
  height: 56px;
  padding: 0 16px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  border-bottom: 1px solid var(--border-subtle);
  flex-shrink: 0;
}

.drawer-header-actions {
  display: flex;
  align-items: center;
  gap: 8px;
}

.danger-hover:hover {
  color: var(--danger);
  background: var(--danger-soft);
}

.drawer-body {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  padding: 16px;
  display: flex;
  flex-direction: column;
  gap: 18px;
}

.field {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.field-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.field-label {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  font-size: 12px;
  font-weight: 600;
  color: var(--text-secondary);
}

.field-input,
.field-textarea {
  width: 100%;
  padding: 9px 12px;
  border-radius: 10px;
  background: var(--bg-input);
  border: 1px solid var(--border-subtle);
  font-size: 13.5px;
  outline: none;
  transition: border-color 0.15s ease;
}

.field-input:focus,
.field-textarea:focus {
  border-color: var(--accent-border);
}

.title-field {
  font-size: 15px;
  font-weight: 600;
}

.field-textarea {
  resize: vertical;
  line-height: 1.55;
}

.quadrant-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 7px;
}

.q-choice {
  display: flex;
  align-items: center;
  gap: 7px;
  padding: 8px 10px;
  border-radius: 10px;
  font-size: 12px;
  background: var(--bg-pill);
  border: 1px solid var(--border-subtle);
  color: var(--text-secondary);
  text-align: left;
  transition: all 0.14s ease;
}

.q-choice.active {
  color: var(--q-color);
  background: rgba(var(--q-rgb), 0.14);
  border-color: rgba(var(--q-rgb), 0.45);
  font-weight: 600;
}

.q-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--q-color);
  flex-shrink: 0;
}

.quick-dates {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.chip-btn {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 4px 9px;
  border-radius: 8px;
  font-size: 11.5px;
  color: var(--text-secondary);
  background: var(--bg-pill);
  border: 1px solid var(--border-subtle);
}

.chip-btn:hover {
  color: var(--text-primary);
  border-color: var(--border-strong);
}

.image-grid {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 8px;
}

.image-thumb-wrap {
  position: relative;
  aspect-ratio: 1;
  border-radius: 10px;
  overflow: hidden;
  border: 1px solid var(--border-subtle);
}

.image-thumb {
  width: 100%;
  height: 100%;
  object-fit: cover;
  cursor: zoom-in;
}

.thumb-del {
  position: absolute;
  top: 4px;
  right: 4px;
  width: 20px;
  height: 20px;
  border-radius: 50%;
  background: rgba(0, 0, 0, 0.65);
  color: #fff;
  display: inline-flex;
  align-items: center;
  justify-content: center;
}

.file-list {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.file-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  padding: 8px 10px;
  border-radius: 10px;
  background: var(--bg-pill);
  border: 1px solid var(--border-subtle);
}

.file-info {
  min-width: 0;
  display: flex;
  flex-direction: column;
}

.file-name {
  font-size: 12.5px;
  font-weight: 500;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.file-size {
  font-size: 11px;
  color: var(--text-muted);
}

.file-actions {
  display: flex;
  align-items: center;
  gap: 4px;
}

.mini-icon {
  width: 26px;
  height: 26px;
  border-radius: 7px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  color: var(--text-secondary);
}

.mini-icon:hover {
  background: var(--bg-pill-hover);
  color: var(--text-primary);
}

.mini-icon.del:hover {
  color: var(--danger);
  background: var(--danger-soft);
}

.lightbox-wrap {
  max-width: 88vw;
  max-height: 88vh;
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.lightbox-img {
  max-width: 85vw;
  max-height: 78vh;
  border-radius: 14px;
  object-fit: contain;
  box-shadow: var(--shadow-lg);
}

.lightbox-bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  color: #fff;
  font-size: 13px;
}

@media (max-width: 960px) {
  .drawer {
    position: fixed;
    top: 60px;
    right: 0;
    bottom: 0;
    box-shadow: var(--shadow-lg);
    z-index: 60;
  }
}

@media (max-width: 680px) {
  .drawer {
    top: 0;
    left: 0;
    width: 100%;
    border-left: none;
  }
}

@media (max-width: 390px) {
  .quadrant-grid {
    grid-template-columns: 1fr;
  }
}
</style>
