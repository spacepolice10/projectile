module Avatarable
  extend ActiveSupport::Concern

  CONTENT_TYPES = %w[ image/jpeg image/png image/gif image/webp ].freeze
  MAXIMUM_SIZE = 5.megabytes
  MAXIMUM_PIXELS = 25_000_000
  THUMBNAIL = { resize_to_fill: [ 256, 256 ], format: :webp, saver: { strip: true } }.freeze
  VARIANT_VERSION = 1

  included do
    has_one_attached :avatar do |attachment|
      attachment.variant :thumbnail, **THUMBNAIL
    end

    validate :acceptable_avatar
  end

  def save_with_avatar(file:, filename:, context: nil)
    return avatar_error("must be smaller than 5 MB") if file.size > MAXIMUM_SIZE

    content_type = Marcel::MimeType.for(file)
    return avatar_error("must be a JPEG, PNG, GIF or WebP image") unless CONTENT_TYPES.include?(content_type)

    require "active_storage/vips"

    image = Vips::Image.new_from_file(file.path, access: :sequential)
    return avatar_error("must have no more than 25 megapixels") if image.width * image.height > MAXIMUM_PIXELS

    file.rewind
    blob = ActiveStorage::Blob.create_and_upload!(io: file, filename: filename, content_type: content_type, identify: false)
    blob.variant(THUMBNAIL).processed

    self.avatar = blob
    save(context: context)
  rescue Vips::Error, ActiveStorage::InvariableError
    avatar_error("could not be processed")
  ensure
    blob.purge_later if blob&.persisted? && !blob.attachments.exists?
  end

  def avatar_version
    avatar.attached? ? avatar.blob.id : "placeholder"
  end

  private
    def acceptable_avatar
      return unless avatar.attached?

      errors.add(:avatar, "must be a JPEG, PNG, GIF or WebP image") unless CONTENT_TYPES.include?(avatar.blob.content_type)
      errors.add(:avatar, "must be smaller than 5 MB") if avatar.blob.byte_size > MAXIMUM_SIZE
    end

    def avatar_error(message)
      errors.add(:avatar, message)
      false
    end
end
