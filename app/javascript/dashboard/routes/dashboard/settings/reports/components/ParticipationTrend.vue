<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import ReportsAPI from 'dashboard/api/reports';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import Button from 'dashboard/components-next/button/Button.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import BarChart from 'shared/components/charts/BarChart.vue';

const props = defineProps({
  from: { type: Number, required: true },
  to: { type: Number, required: true },
  type: { type: String, required: true },
  entities: { type: Array, required: true },
  metrics: { type: Array, required: true },
});

const { t, locale } = useI18n();
const { run, isPending } = useAbortableRequest();
const intervals = computed(() => ({
  day: t('REPORT.GROUPING_OPTIONS.DAY'),
  week: t('REPORT.GROUPING_OPTIONS.WEEK'),
  month: t('REPORT.GROUPING_OPTIONS.MONTH'),
}));
const interval = ref('day');
const MAX_BUCKETS = 4000;
const daysPerInterval = { day: 1, week: 7, month: 31 };
const allowed = unit =>
  props.to + 1 - props.from <= MAX_BUCKETS * daysPerInterval[unit] * 86400;

watch(
  () => [props.from, props.to],
  () => {
    if (!allowed(interval.value))
      interval.value = allowed('week') ? 'week' : 'month';
  },
  { immediate: true }
);
const entityId = ref(null);
const result = ref(null);
const failed = ref(false);
const selected = ref('outgoing_messages_count');
const metric = computed(
  () =>
    props.metrics.find(item => item.key === selected.value) || props.metrics[0]
);
const language = computed(() => locale.value.replace('_', '-'));
const number = computed(() => new Intl.NumberFormat(language.value));
const formatValue = value => number.value.format(value);

const dates = computed(() => {
  const options = { month: 'short', timeZone: 'UTC' };
  if (interval.value !== 'month') options.day = 'numeric';
  if (
    interval.value === 'month' ||
    new Date(props.from * 1000).getFullYear() !==
      new Date(props.to * 1000).getFullYear()
  )
    options.year = 'numeric';
  return new Intl.DateTimeFormat(language.value, options);
});

// The server sends local calendar dates. Never shift those labels by the browser offset.
const calendarDay = seconds => {
  const date = new Date(seconds * 1000);
  return Date.UTC(date.getFullYear(), date.getMonth(), date.getDate());
};

const label = date => {
  const start = new Date(date + 'T00:00:00Z');
  if (interval.value !== 'week') return dates.value.format(start);
  const end = new Date(start);
  end.setUTCDate(start.getUTCDate() + 6);
  return dates.value.formatRange(
    Math.max(start.getTime(), calendarDay(props.from)),
    Math.min(end.getTime(), calendarDay(props.to))
  );
};

const chart = computed(() => ({
  categories: result.value.points.map(point => label(point.date)),
  series: [
    {
      id: metric.value.key,
      label: metric.value.label,
      color: 'rgb(var(--blue-9))',
      data: result.value.points.map(point => point[metric.value.key]),
    },
  ],
}));

const load = async () => {
  failed.value = false;
  result.value = null;
  try {
    await run(async signal => {
      const { data } = await ReportsAPI.getParticipationTrend({
        from: props.from,
        to: props.to,
        type: props.type,
        interval: interval.value,
        entityId: entityId.value,
        signal,
      });
      if (!signal.aborted) result.value = data;
    });
  } catch {
    failed.value = true;
  }
};

watch([() => props.from, () => props.to, interval, entityId], load, {
  immediate: true,
});
defineExpose({ load });
</script>

<template>
  <div
    class="my-4 min-w-0 border-y border-n-weak py-4 text-sm text-n-slate-12"
    :aria-busy="isPending"
  >
    <div class="flex flex-wrap items-center gap-3">
      <h3 class="me-auto font-medium">{{ t('PARTICIPATION_REPORT.TREND') }}</h3>
      <select
        v-model="entityId"
        :aria-label="
          type === 'agent'
            ? t('SUMMARY_REPORTS.AGENT')
            : t('SUMMARY_REPORTS.INBOX')
        "
        class="max-w-full rounded-lg border border-n-weak bg-n-solid-2 p-2 sm:max-w-[15rem]"
      >
        <option :value="null">
          {{
            type === 'agent'
              ? t('PARTICIPATION_REPORT.ALL_AGENTS')
              : t('PARTICIPATION_REPORT.ALL_INBOXES')
          }}
        </option>
        <option v-for="entity in entities" :key="entity.id" :value="entity.id">
          {{ entity.name }}
        </option>
      </select>
      <div class="flex gap-1 rounded-lg bg-n-slate-3 p-1">
        <button
          v-for="(title, item) in intervals"
          :key="item"
          type="button"
          :aria-pressed="interval === item"
          :disabled="!allowed(item)"
          class="rounded-md px-3 py-1 text-sm disabled:opacity-50"
          :class="
            interval === item
              ? 'bg-n-solid-1 text-n-blue-11 shadow-sm'
              : 'text-n-slate-11 hover:text-n-slate-12'
          "
          @click="interval = item"
        >
          {{ title }}
        </button>
      </div>
    </div>
    <p class="mt-2 text-xs text-n-slate-11">
      {{ t('PARTICIPATION_REPORT.PERIOD_HINT') }}
    </p>
    <div
      v-if="failed"
      class="my-4 flex items-center gap-3 text-n-ruby-11"
      role="alert"
    >
      {{ t('REPORT.DATA_FETCHING_FAILED') }}
      <Button sm faded :label="t('PARTICIPATION_REPORT.RETRY')" @click="load" />
    </div>
    <div v-else-if="isPending" class="flex h-64 items-center justify-center">
      <Spinner class="text-n-brand" />
    </div>
    <template v-else-if="result">
      <div class="my-3 grid grid-cols-2 gap-2 md:grid-cols-4">
        <button
          v-for="item in metrics"
          :key="item.key"
          type="button"
          class="flex flex-col justify-between gap-1 rounded-lg border p-3 text-start"
          :class="
            metric.key === item.key
              ? 'border-n-blue-8 bg-n-blue-2 text-n-blue-11'
              : 'border-n-weak hover:bg-n-slate-3'
          "
          :aria-pressed="metric.key === item.key"
          @click="selected = item.key"
        >
          <span class="text-xs">{{ item.label }}</span>
          <span class="text-lg font-semibold tabular-nums">{{
            formatValue(result.totals[item.key])
          }}</span>
        </button>
      </div>
      <div class="flex h-64 min-w-0 items-center justify-center">
        <BarChart
          :data="chart"
          :height="256"
          timeseries
          :aria-label="metric.label"
          :format-value="formatValue"
        />
      </div>
    </template>
  </div>
</template>
