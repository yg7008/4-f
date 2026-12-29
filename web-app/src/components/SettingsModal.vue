<script setup lang="ts">
import { ref } from 'vue'
import { Download, RotateCcw, Trash2, Upload, X } from 'lucide-vue-next'
import { QUADRANTS } from '@/types/focus'
import { useFocusStore } from '@/stores/useFocusStore'

const store = useFocusStore()
const importInputRef = ref<HTMLInputElement | null>(null)
const importError = ref<string | null>(null)

function exportJson(): void {
  const json = store.exportBackupJson()
  const blob = new Blob([json], { type: 'application/json;charset=utf-8' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  const stamp = new Date().toISOString().slice(0, 10)
  a.href = url
  a.download = `focus-backup-${stamp}.json`
  a.click()
  window.setTimeout(() => URL.revokeObjectURL(url), 1000)
  store.showToast('已导出本地 JSON 备份')
}

async function onImportFile(e: Event): Promise<void> {
  importError.value = null
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  try {
    const text = await file.text()
    await store.importBackupJson(text)
  } catch (err) {
    importError.value = err instanceof Error ? err.message : '导入失败，请检查 JSON 文件'
  } finally {
    input.value = ''
  }
}

async function toggleBrowserNotification(e: Event): Promise<void> {
  const checked = (e.target as HTMLInputElement).checked
  if (checked && typeof Notification !== 'undefined' && Notification.permission === 'default') {
    const perm = await Notification.requestPermission()
    store.settings.value.browserNotificationEnabled = perm === 'granted'
    if (perm !== 'granted') {
      store.showToast('未授予浏览器通知权限')
    }
    return
  }
  store.settings.value.browserNotificationEnabled = checked
}
</script>

<template>
  <div
    v-if="store.settingsOpen.value"
    class="modal-backdrop"
    @click="store.settingsOpen.value = false"
  >
    <div class="modal-card settings-card" role="dialog" aria-modal="true" aria-label="设置与本地数据" @click.stop>
      <header class="modal-head">
        <h3>设置与本地数据</h3>
        <button class="icon-btn" aria-label="关闭设置" @click="store.settingsOpen.value = false">
          <X :size="16" />
        </button>
      </header>

      <div class="settings-body">
        <section class="setting-group">
          <h4>外观与显示</h4>
          <div class="setting-row">
            <div>
              <div class="row-title">界面主题</div>
              <div class="row-desc">切换深色或浅色视觉风格</div>
            </div>
            <div class="seg-group">
              <button
                class="seg-btn"
                :class="{ active: store.settings.value.theme === 'dark' }"
                @click="store.settings.value.theme = 'dark'"
              >
                深色
              </button>
              <button
                class="seg-btn"
                :class="{ active: store.settings.value.theme === 'light' }"
                @click="store.settings.value.theme = 'light'"
              >
                浅色
              </button>
            </div>
          </div>

          <label class="setting-row toggle-row">
            <div>
              <div class="row-title">显示已完成任务</div>
              <div class="row-desc">关闭后仅展示待办事项</div>
            </div>
            <input v-model="store.settings.value.showCompleted" type="checkbox" class="switch" />
          </label>
        </section>

        <section class="setting-group">
          <h4>提醒设置</h4>
          <label class="setting-row toggle-row">
            <div>
              <div class="row-title">逾期弹窗提醒</div>
              <div class="row-desc">存在逾期未完成任务时在页面内弹窗提醒</div>
            </div>
            <input
              v-model="store.settings.value.overdueReminderEnabled"
              type="checkbox"
              class="switch"
            />
          </label>

          <label class="setting-row toggle-row">
            <div>
              <div class="row-title">浏览器系统通知</div>
              <div class="row-desc">允许通过浏览器原生通知推送逾期提醒</div>
            </div>
            <input
              :checked="store.settings.value.browserNotificationEnabled"
              type="checkbox"
              class="switch"
              @change="toggleBrowserNotification"
            />
          </label>
        </section>

        <section class="setting-group">
          <div class="group-head">
            <h4>自定义象限名称</h4>
            <button class="chip-btn" @click="store.resetQuadrantNames()">
              <RotateCcw :size="12" />
              恢复默认
            </button>
          </div>
          <div class="q-name-grid">
            <div v-for="q in QUADRANTS" :key="q.key" class="q-name-item">
              <span class="q-tag" :style="{ color: q.color }">{{ q.shortTag }}</span>
              <input
                :value="store.settings.value.quadrantNames[q.key]"
                type="text"
                class="name-input"
                @input="store.updateQuadrantName(q.key, ($event.target as HTMLInputElement).value)"
              />
            </div>
          </div>
        </section>

        <section class="setting-group">
          <h4>纯离线数据管理（IndexedDB）</h4>
          <p class="offline-note">
            当前共 {{ store.stats.value.total }} 项任务（已完成 {{ store.stats.value.completed }} 项），所有数据仅存储在当前浏览器本地，无任何网络上传。
          </p>
          <div class="data-actions">
            <button class="pill-btn" @click="exportJson">
              <Download :size="14" />
              导出 JSON 备份
            </button>
            <button class="pill-btn" @click="importInputRef?.click()">
              <Upload :size="14" />
              导入 JSON 备份
            </button>
            <button
              class="pill-btn danger"
              :disabled="store.stats.value.completed === 0"
              @click="store.clearCompletedTasks()"
            >
              <Trash2 :size="14" />
              清空已完成
            </button>
            <input
              ref="importInputRef"
              type="file"
              accept="application/json,.json"
              hidden
              @change="onImportFile"
            />
          </div>
          <p v-if="importError" class="err-text">{{ importError }}</p>
        </section>
      </div>
    </div>
  </div>
</template>

<style scoped>
.settings-card {
  max-width: 560px;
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

.settings-body {
  padding: 16px 18px 20px;
  display: flex;
  flex-direction: column;
  gap: 20px;
}

.setting-group {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.group-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.setting-group h4 {
  margin: 0;
  font-size: 13px;
  color: var(--accent);
}

.setting-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 10px 12px;
  border-radius: 12px;
  background: var(--bg-pill);
}

.toggle-row {
  cursor: pointer;
}

.row-title {
  font-size: 13.5px;
  font-weight: 500;
}

.row-desc {
  font-size: 12px;
  color: var(--text-muted);
  margin-top: 2px;
}

.seg-group {
  display: inline-flex;
  padding: 3px;
  border-radius: 999px;
  background: var(--bg-input);
  border: 1px solid var(--border-subtle);
}

.seg-btn {
  padding: 4px 12px;
  border-radius: 999px;
  font-size: 12px;
  color: var(--text-secondary);
}

.seg-btn.active {
  background: var(--accent-soft);
  color: var(--accent);
  font-weight: 600;
}

.switch {
  width: 18px;
  height: 18px;
  accent-color: var(--accent-strong);
}

.q-name-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 8px;
}

.q-name-item {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 6px 10px;
  border-radius: 10px;
  background: var(--bg-input);
  border: 1px solid var(--border-subtle);
}

.q-tag {
  font-size: 12px;
  font-weight: 700;
}

.name-input {
  flex: 1;
  min-width: 0;
  border: none;
  background: transparent;
  font-size: 13px;
  outline: none;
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

.offline-note {
  margin: 0;
  font-size: 12.5px;
  color: var(--text-secondary);
  line-height: 1.5;
}

.data-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.err-text {
  margin: 0;
  font-size: 12px;
  color: var(--danger);
}

@media (max-width: 480px) {
  .q-name-grid {
    grid-template-columns: 1fr;
  }
  .setting-row {
    flex-wrap: wrap;
  }
}
</style>
