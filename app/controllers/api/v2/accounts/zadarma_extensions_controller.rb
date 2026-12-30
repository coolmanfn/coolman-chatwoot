class Api::V2::Accounts::ZadarmaExtensionsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def index
    mappings = Current.account.zadarma_extensions.active.mappings
    observed = Current.account.zadarma_calls.where(voicemail: false).where.not(extension: '').distinct.pluck(:pbx_id, :extension)
    render json: (observed | mappings.keys).sort.map { |key| mapping_entry(key, mappings[key]) }
  end

  def update
    extension = params[:extension]
    agent = params[:agent_id]
    return head :unprocessable_entity unless extension.is_a?(String) && extension.match?(ZadarmaExtension::NUMBER_FORMAT)
    return head :unprocessable_entity unless valid_agent?(agent)

    member = Current.account.account_users.find_by!(user_id: agent) if agent
    assignment = Zadarma::ExtensionAssignment.new(Current.account, params.fetch(:pbx_id, ZadarmaExtension::DEFAULT_PBX))
    assignment.map_observed!(extension, member)
    head :no_content
  rescue Zadarma::ExtensionAssignment::Conflict, ActiveRecord::RecordNotUnique
    head :unprocessable_entity
  end

  private

  def valid_agent?(agent)
    params.key?(:agent_id) && (agent.nil? || agent.is_a?(Integer))
  end

  def mapping_entry(key, agent)
    pbx, number = key
    entry = { extension: number, agent_id: agent }
    entry[:pbx_id] = pbx unless pbx == ZadarmaExtension::DEFAULT_PBX
    entry
  end
end
