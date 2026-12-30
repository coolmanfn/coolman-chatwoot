class Api::V2::Accounts::ParticipationReportsController < Api::V1::Accounts::BaseController
  def index
    authorize :report, :view?
    return head :unprocessable_entity unless %w[agent inbox].include?(params[:group_by]) && valid_participation_range?

    range = Time.zone.at(params[:since].to_i)...Time.zone.at(params[:until].to_i)
    render json: V2::Reports::ParticipationBuilder.new(account: Current.account, dimension: params[:group_by], range: range).build
  end

  private

  def valid_participation_range?
    %i[since until].all? { |key| params[key].is_a?(String) && params[key].match?(/\A\d{1,10}\z/) } &&
      params[:since].to_i < params[:until].to_i
  end
end
