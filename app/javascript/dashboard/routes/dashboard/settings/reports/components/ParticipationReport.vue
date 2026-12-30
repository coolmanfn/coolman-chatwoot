<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import ReportsAPI from 'dashboard/api/reports';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import Button from 'dashboard/components-next/button/Button.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';

import ParticipationTrend from './ParticipationTrend.vue';
import ZadarmaExtensions from './ZadarmaExtensions.vue';

const props = defineProps({
  from: { type: Number, required: true },
  to: { type: Number, required: true },
  type: { type: String, required: true },
});

const { t } = useI18n();
const { run, isPending } = useAbortableRequest();
const rows = ref([]);
const failed = ref(false);
const trend = ref(null);
const hasZadarma = computed(
  () => rows.value[0]?.zadarma_answered !== undefined
);
const agents = computed(() => rows.value.filter(row => !row.unmapped));
const metrics = computed(() => {
  const columns = [
    [
      'outgoing_messages_count',
      t('PARTICIPATION_REPORT.OUTGOING'),
      'fill-n-brand',
    ],
    [
      'unique_conversations_count',
      t('PARTICIPATION_REPORT.UNIQUE'),
      'fill-n-teal-9',
    ],
  ];
  if (rows.value[0]?.answered_calls_count !== undefined) {
    columns.push([
      'answered_calls_count',
      t('PARTICIPATION_REPORT.ANSWERED'),
      'fill-n-iris-9',
    ]);
  }
  if (hasZadarma.value) {
    columns.push(
      [
        'zadarma_answered',
        t('PARTICIPATION_REPORT.ZD_ANSWERED'),
        'fill-n-teal-9',
      ],
      [
        'zadarma_outgoing',
        t('PARTICIPATION_REPORT.ZD_OUTGOING'),
        'fill-n-brand',
      ],
      [
        'zadarma_connected',
        t('PARTICIPATION_REPORT.ZD_CONNECTED'),
        'fill-n-iris-9',
      ],
      [
        'zadarma_callbacks',
        t('PARTICIPATION_REPORT.ZD_CALLBACKS'),
        'fill-n-amber-9',
      ]
    );
  }
  return columns.map(([key, label, color]) => ({
    key,
    label,
    color,
    maximum: rows.value.reduce((max, row) => Math.max(max, row[key] ?? 0), 1),
  }));
});

const load = async ({ keepMappings = false } = {}) => {
  failed.value = false;
  if (keepMappings) trend.value?.load();
  else rows.value = [];
  try {
    await run(async signal => {
      const { data } = await ReportsAPI.getParticipation({ ...props, signal });
      if (!signal.aborted) rows.value = data;
    });
  } catch {
    failed.value = true;
  }
};

watch(() => [props.from, props.to, props.type], load, { immediate: true });
</script>

<template>
  <section
    class="mt-5 rounded-xl bg-n-solid-2 shadow outline outline-1 outline-n-container p-4"
    :aria-busy="isPending"
  >
    <h2 class="text-base font-medium text-n-slate-12">
      {{ t('PARTICIPATION_REPORT.TITLE') }}
    </h2>
    <p class="my-2 text-sm text-n-slate-11">
      {{
        type === 'agent'
          ? t('PARTICIPATION_REPORT.AGENT')
          : t('PARTICIPATION_REPORT.INBOX')
      }}
    </p>
    <p v-if="hasZadarma" class="my-2 text-sm text-n-slate-11">
      {{ t('PARTICIPATION_REPORT.ZD_HINT') }}
    </p>
    <ZadarmaExtensions
      v-if="
        hasZadarma &&
        type === 'agent' &&
        $store?.getters.getCurrentRole === 'administrator'
      "
      :agents="agents"
      @saved="load({ keepMappings: true })"
    />
    <ParticipationTrend
      ref="trend"
      :key="type"
      :from="from"
      :to="to"
      :type="type"
      :entities="agents"
      :metrics="metrics"
    />
    <Spinner v-if="isPending" class="my-4 mx-auto text-n-brand" />
    <div v-else-if="failed" class="flex items-center gap-3 text-n-ruby-11">
      {{ t('REPORT.DATA_FETCHING_FAILED') }}
      <Button sm faded :label="t('PARTICIPATION_REPORT.RETRY')" @click="load" />
    </div>
    <p v-else-if="!rows.length" class="text-sm text-n-slate-11">
      {{ t('PARTICIPATION_REPORT.EMPTY') }}
    </p>
    <div v-else class="max-h-[28rem] overflow-auto">
      <table class="w-full text-sm text-start text-n-slate-12">
        <thead class="sticky top-0 z-10 bg-n-solid-2">
          <tr>
            <th
              scope="col"
              class="sticky start-0 bg-n-solid-2 py-3 pe-4 text-start"
            >
              {{
                type === 'agent'
                  ? t('SUMMARY_REPORTS.AGENT')
                  : t('SUMMARY_REPORTS.INBOX')
              }}
            </th>
            <th
              v-for="metric in metrics"
              :key="metric.key"
              scope="col"
              class="p-3 min-w-[11rem] text-start"
            >
              {{ metric.label }}
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            v-for="row in rows"
            :key="row.id ?? `${row.pbx_id}-${row.extension}`"
            class="border-t border-n-weak"
          >
            <th
              scope="row"
              class="sticky start-0 bg-n-solid-2 py-3 pe-4 text-start font-medium"
            >
              <span v-if="row.unmapped" class="text-n-amber-11">
                {{
                  type === 'agent'
                    ? t('PARTICIPATION_REPORT.UNMAPPED')
                    : t('PARTICIPATION_REPORT.NO_INBOX')
                }}
                {{ row.pbx_id === 'default' ? '' : row.pbx_id }}
                {{ row.extension }}
              </span>
              <router-link
                v-else
                :to="{
                  name: `${type}_reports_show`,
                  params: { id: row.id },
                  query: $route.query,
                }"
                class="hover:underline"
              >
                {{ row.name }}
              </router-link>
            </th>
            <td v-for="metric in metrics" :key="metric.key" class="p-3">
              <span v-if="row[metric.key] === undefined">{{
                t('PARTICIPATION_REPORT.NOT_APPLICABLE')
              }}</span>
              <div v-else class="flex items-center gap-3 tabular-nums">
                <svg
                  aria-hidden="true"
                  class="h-2 flex-1 rounded bg-n-slate-3 rtl:-scale-x-100"
                  width="100%"
                >
                  <rect
                    :class="metric.color"
                    :width="`${(100 * row[metric.key]) / metric.maximum}%`"
                    height="100%"
                    rx="3"
                  />
                </svg>
                {{ row[metric.key].toLocaleString() }}
              </div>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
  </section>
</template>
