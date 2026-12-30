<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import ReportsAPI from 'dashboard/api/reports';
import Button from 'dashboard/components-next/button/Button.vue';

defineProps({ agents: { type: Array, required: true } });
const emit = defineEmits(['saved']);
const { t } = useI18n();
const entries = ref([]);
const open = ref(false);
const busy = ref(false);
const error = ref(false);

const toggle = async () => {
  if (open.value) {
    open.value = false;
    return;
  }
  busy.value = true;
  error.value = false;
  try {
    const { data } = await ReportsAPI.getZadarmaExtensions();
    entries.value = data.map(item => ({ ...item, selected: item.agent_id }));
    open.value = true;
  } catch {
    error.value = true;
  } finally {
    busy.value = false;
  }
};

const save = async item => {
  busy.value = true;
  error.value = false;
  try {
    await ReportsAPI.setZadarmaExtension(
      item.extension,
      item.selected,
      item.pbx_id
    );
    item.agent_id = item.selected;
    emit('saved');
  } catch {
    error.value = true;
  } finally {
    busy.value = false;
  }
};
</script>

<template>
  <div class="my-3 text-sm text-n-slate-12">
    <Button
      sm
      faded
      :disabled="busy"
      :label="t('PARTICIPATION_REPORT.MAP')"
      @click="toggle"
    />
    <p v-if="error" role="alert" class="mt-2 text-n-ruby-11">
      {{ t('PARTICIPATION_REPORT.MAPPING_ERROR') }}
    </p>
    <div v-if="open" class="mt-2 grid gap-2 max-h-64 overflow-auto">
      <p class="text-n-slate-11">
        {{ t('PARTICIPATION_REPORT.MAPPING_HINT') }}
      </p>
      <p v-if="!entries.length">{{ t('PARTICIPATION_REPORT.EMPTY') }}</p>
      <div
        v-for="item in entries"
        :key="`${item.pbx_id}-${item.extension}`"
        class="flex items-center gap-3"
      >
        <label class="flex items-center gap-2">
          {{ item.pbx_id }} {{ item.extension }}
          <select
            v-model="item.selected"
            :disabled="busy"
            class="rounded-lg border border-n-weak bg-n-solid-2 p-2"
          >
            <option :value="null">
              {{ t('PARTICIPATION_REPORT.UNMAPPED') }}
            </option>
            <option v-for="agent in agents" :key="agent.id" :value="agent.id">
              {{ agent.name }}
            </option>
          </select>
        </label>
        <Button
          sm
          :label="t('PARTICIPATION_REPORT.SAVE')"
          :disabled="busy || item.selected === item.agent_id"
          @click="save(item)"
        />
      </div>
    </div>
  </div>
</template>
