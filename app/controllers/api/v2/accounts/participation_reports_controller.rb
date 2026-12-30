class Api::V2::Accounts::ParticipationReportsController < Api::V1::Accounts::BaseController
  def index
    authorize :report, :view?
    return head :unprocessable_entity unless %w[agent inbox].include?(params[:group_by]) && valid_participation_range?

    return render json: builder.build unless params.key?(:interval)
    return head :unprocessable_entity unless valid_trend?

    render json: builder.trend(**trend_options)
  end

  private

  def builder
    range = Time.zone.at(params[:since].to_i)...Time.zone.at(params[:until].to_i)
    V2::Reports::ParticipationBuilder.new(account: Current.account, dimension: params[:group_by], range: range)
  end

  def trend_options
    { interval: params[:interval], zone: params[:time_zone], entity_id: params[:entity_id]&.to_i }
  end

  def valid_trend?
    V2::Reports::ParticipationTrend::INTERVALS.include?(params[:interval]) &&
      valid_granularity? &&
      TZInfo::Timezone.all_identifiers.include?(params[:time_zone]) &&
      (!params.key?(:entity_id) || (params[:entity_id].is_a?(String) && params[:entity_id].match?(/\A[1-9]\d{0,17}\z/)))
  end

  # Bound the number of zero-filled buckets even for a very large custom range.
  def valid_granularity?
    unit = { 'day' => 1.day, 'week' => 1.week, 'month' => 31.days }.fetch(params[:interval])
    params[:until].to_i - params[:since].to_i <= unit * 4000
  end

  def valid_participation_range?
    %i[since until].all? { |key| params[key].is_a?(String) && params[key].match?(/\A\d{1,10}\z/) } &&
      params[:since].to_i < params[:until].to_i
  end
end
