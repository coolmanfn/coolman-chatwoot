class V2::Reports::ParticipationTrend
  pattr_initialize [:range!, :interval!, :zone!]

  INTERVALS = %w[day week month].freeze

  def build(messages, calls, zadarma)
    grouped = by_period(messages, :created_at)
    series = {
      outgoing_messages_count: grouped.count,
      unique_conversations_count: grouped.distinct.count(:conversation_id)
    }
    series[:answered_calls_count] = by_period(calls, :created_at).count if calls
    series.merge!(call_series(zadarma)) if zadarma

    totals = series.transform_values { |counts| counts.values.sum }
    # A conversation can have replies in multiple buckets or from multiple agents.
    totals[:unique_conversations_count] = messages.distinct.count(:conversation_id)
    { totals: totals, points: points(series) }
  end

  private

  def by_period(scope, column)
    options = { range: range, time_zone: zone, permit: INTERVALS }
    options[:week_start] = :monday if interval == 'week'
    scope.group_by_period(interval, column, **options)
  end

  def call_series(calls)
    outgoing = calls.where(direction: 'outgoing')
    {
      zadarma_answered: by_period(calls.where(direction: 'incoming'), :started_at).count,
      zadarma_outgoing: by_period(outgoing, :started_at).count,
      zadarma_connected: by_period(outgoing.where(disposition: 'answered'), :started_at).count,
      zadarma_callbacks: by_period(outgoing.where.not(callback_of: nil), :started_at).count
    }
  end

  def points(series)
    series.fetch(:outgoing_messages_count).keys.map do |date|
      series.transform_values { |counts| counts.fetch(date, 0) }.merge(date: date.iso8601)
    end
  end
end
