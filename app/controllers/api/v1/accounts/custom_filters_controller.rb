class Api::V1::Accounts::CustomFiltersController < Api::V1::Accounts::BaseController
  wrap_parameters :custom_filter, include: %i[name filter_type query shared_with_all shared_agent_ids]

  before_action :check_authorization
  before_action :fetch_custom_filters, only: [:index]
  before_action :fetch_custom_filter, only: [:show, :update, :destroy]
  before_action :validate_payload, only: [:create, :update]
  DEFAULT_FILTER_TYPE = 'conversation'.freeze

  def index; end

  def show; end

  def create
    @custom_filter = Current.account.custom_filters.create!(
      permitted_payload.merge(user: Current.user)
    )
  end

  def update
    @custom_filter.update!(permitted_payload)
  end

  def destroy
    @custom_filter.destroy!
    head :no_content
  end

  private

  def fetch_custom_filters
    @custom_filters = CustomFilter.visible_to(Current.account_user)
                                  .where(filter_type: permitted_params[:filter_type] || DEFAULT_FILTER_TYPE)
                                  .preload(:shared_account_users)
  end

  def fetch_custom_filter
    scope = action_name == 'show' ? CustomFilter.visible_to(Current.account_user) : Current.account.custom_filters.where(user: Current.user)
    @custom_filter = scope.find(permitted_params[:id])
  end

  def permitted_payload
    @permitted_payload ||= params.require(:custom_filter).permit(:name, :filter_type, :shared_with_all, query: {}).tap do |payload|
      validate_sharing_params(payload)
    end
  end

  def validate_sharing_params(payload)
    attributes = params.require(:custom_filter)
    if attributes.key?(:shared_with_all) && [true, false].exclude?(attributes[:shared_with_all])
      raise CustomExceptions::CustomFilter::InvalidValue.new(attribute_name: 'shared_with_all')
    end
    return unless attributes.key?(:shared_agent_ids) || payload[:shared_with_all]

    payload[:shared_account_users] = shared_account_users(attributes.fetch(:shared_agent_ids, []))
  end

  def shared_account_users(ids)
    raise CustomExceptions::CustomFilter::InvalidValue.new(attribute_name: 'shared_agent_ids') unless ids.is_a?(Array) && ids.all?(Integer)

    recipients = Current.account.account_users.where(user_id: ids).where.not(user_id: Current.user.id).to_a
    raise CustomExceptions::CustomFilter::InvalidValue.new(attribute_name: 'shared_agent_ids') unless recipients.size == ids.size

    recipients
  end

  def validate_payload
    query = permitted_payload.fetch(:query, {})
    return unless query.key?(:payload)

    payload = query[:payload]
    unless payload.is_a?(Array) && payload.all?(ActionController::Parameters)
      raise CustomExceptions::CustomFilter::InvalidValue.new(attribute_name: 'payload')
    end

    payload.each do |condition|
      ::Filters::DateFilterHelper.timezone(condition[:timezone]) if condition.key?(:timezone)
    end
  rescue CustomExceptions::CustomFilter::InvalidValue => e
    render_could_not_create_error(e.message)
  end

  def permitted_params
    params.permit(:id, :filter_type)
  end
end
