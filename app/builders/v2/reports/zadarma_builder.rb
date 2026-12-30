class V2::Reports::ZadarmaBuilder
  pattr_initialize [:account!, :dimension!, :range!]

  EMPTY = { zadarma_answered: 0, zadarma_outgoing: 0, zadarma_connected: 0, zadarma_callbacks: 0 }.freeze

  def append_to(rows)
    return rows unless account.zadarma_calls.exists?

    by_id = rows.index_by { |row| row[:id] }
    rows.each { |row| row.merge!(EMPTY) }
    grouped_calls.each do |group|
      entity, pbx, extension, direction, status, count, callbacks = group
      row = by_id[entity] || unknown_row(pbx, extension)
      increment(row, direction, status, count, callbacks)
    end
    rows + unknown.values
  end

  def trend_calls(entity_id)
    return unless account.zadarma_calls.exists?
    return eligible_calls unless entity_id

    calls, entity = attributed_calls
    calls.where(entity.eq(entity_id))
  end

  private

  def eligible_calls
    calls = account.zadarma_calls.where(started_at: range)
    answered = calls.where(direction: 'incoming', disposition: 'answered', voicemail: false).where.not(extension: '')
    calls.where(direction: 'outgoing').or(answered)
  end

  def attributed_calls
    calls = eligible_calls
    table = ZadarmaCall.arel_table
    entity = table[:inbox_id]
    if dimension == 'agent'
      calls = calls.joins(*ownership_joins)
      entity = Arel::Nodes::NamedFunction.new('COALESCE', [table[:agent_id], AccountUser.arel_table[:user_id]])
    end
    [calls, entity]
  end

  def grouped_calls
    calls, entity = attributed_calls
    table = ZadarmaCall.arel_table
    columns = [entity, table[:pbx_id], table[:extension], table[:direction], table[:disposition]]
    calls.group(*columns).pluck(*columns, table[:id].count, table[:callback_of].count)
  end

  # Calls with an explicit agent keep their snapshot. Late imports use ownership at call start.
  def ownership_joins
    call = ZadarmaCall.arel_table
    line = ZadarmaExtension.arel_table
    member = AccountUser.arel_table
    match = ownership_match(call, line)
    call.outer_join(line).on(call[:agent_id].eq(nil).and(match))
        .outer_join(member).on(member[:id].eq(line[:account_user_id]).and(member[:account_id].eq(call[:account_id]))).join_sources
  end

  def ownership_match(call, line)
    match = [:account_id, :pbx_id, :extension].map { |key| line[key].eq(call[key]) }.reduce(:and)
    instant = call[:started_at]
    started = line[:starts_at].eq(nil).or(line[:starts_at].lteq(instant))
    match.and(started).and(line[:ends_at].eq(nil).or(line[:ends_at].gt(instant)))
  end

  def increment(row, direction, status, count, callbacks)
    if direction == 'incoming'
      row[:zadarma_answered] += count
    else
      row[:zadarma_outgoing] += count
      row[:zadarma_connected] += count if status == 'answered'
      row[:zadarma_callbacks] += callbacks
    end
  end

  def unknown
    @unknown ||= {}
  end

  def unknown_row(pbx, extension)
    number = dimension == 'agent' ? extension : ''
    unknown[[pbx, number]] ||= EMPTY.merge(id: nil, unmapped: true, pbx_id: pbx, extension: number)
  end
end
