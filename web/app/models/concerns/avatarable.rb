module Avatarable
  extend ActiveSupport::Concern

  CONTENT_TYPE_LIST = %w[ image/jpeg image/png image/gif image/webp ].freeze
  MAXIMUM_SIZE = 5.megabytes
  MAXIMUM_PIXELS = 25_000_000
  THUMBNAIL = { resize_to_fill: [ 256, 256 ], format: :webp, saver: { strip: true } }.freeze
  VARIANT_VERSION = 1

  included do
    has_one_attached :avatar, dependent: :purge_later do |attachment|
      attachment.variant :thumbnail, **THUMBNAIL, preprocessed: true
    end

    validate :acceptable_avatar
  end

  def avatar_version
    avatar_attachment&.persisted? ? avatar_attachment.blob_id : "placeholder"
  end

  private
    def acceptable_avatar
      if (change = attachment_changes["avatar"]).is_a?(ActiveStorage::Attached::Changes::CreateOne)
        validate_pending_avatar(change)
      elsif avatar.attached?
        errors.add(:avatar, "must be a JPEG, PNG, GIF or WebP image") unless CONTENT_TYPE_LIST.include?(avatar.blob.content_type)
        errors.add(:avatar, "must be smaller than 5 MB") if avatar.blob.byte_size > MAXIMUM_SIZE
      end
    end

    def validate_pending_avatar(change)
      return errors.add(:avatar, "must be smaller than 5 MB") if change.blob.byte_size > MAXIMUM_SIZE

      io = attachable_io(change.attachable)
      unless io
        errors.add(:avatar, "must be a JPEG, PNG, GIF or WebP image") unless CONTENT_TYPE_LIST.include?(change.blob.content_type)
        return
      end

      content_type = Marcel::MimeType.for(io)
      io.rewind
      return errors.add(:avatar, "must be a JPEG, PNG, GIF or WebP image") unless CONTENT_TYPE_LIST.include?(content_type)

      require "active_storage/vips"
      image = if io.respond_to?(:path) && io.path
        Vips::Image.new_from_file(io.path, access: :sequential)
      else
        Vips::Image.new_from_buffer(io.read, "").tap { io.rewind }
      end

      errors.add(:avatar, "must have no more than 25 megapixels") if image.width * image.height > MAXIMUM_PIXELS
    rescue Vips::Error
      errors.add(:avatar, "could not be processed")
    end

    def attachable_io(attachable)
      case attachable
      when ActionDispatch::Http::UploadedFile, Rack::Test::UploadedFile then attachable.tempfile
      when Hash then attachable[:io]
      when File then attachable
      end
    end
end
