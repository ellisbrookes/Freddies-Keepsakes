# frozen_string_literal: true

# Creates one variant per option value (e.g. one per size) on the chosen
# products, copying each product's price, cost and dimensions. Variants that
# already exist are left alone, so it's safe to run more than once.
#
# Dry run (default, changes nothing):
#   bin/rails shop:create_size_variants PRODUCTS=baby-blanket,teddy-bear
#
# Make the changes:
#   bin/rails shop:create_size_variants PRODUCTS=baby-blanket,teddy-bear APPLY=1
#
# Options:
#   PRODUCTS     comma-separated product slugs, or "all" (required)
#   SIZES        comma-separated option value names to use, e.g. 0-3m,3-6m
#                (default: every value of the option type)
#   OPTION_TYPE  option type name (default: size)
#   STOCK        stock to give each new variant at every stock location
#                (default: none, so new variants start out of stock)
#   APPLY=1      actually save; without it the task only prints the plan
namespace :shop do
  desc "Create a variant for each size on the given products (dry run unless APPLY=1)"
  task create_size_variants: :environment do
    SizeVariantCreator.new(
      products: ENV["PRODUCTS"],
      sizes: ENV["SIZES"],
      option_type: ENV.fetch("OPTION_TYPE", "size"),
      stock: ENV["STOCK"],
      apply: ENV["APPLY"] == "1"
    ).run
  rescue ArgumentError => e
    abort e.message
  end
end

class SizeVariantCreator
  def initialize(products:, sizes: nil, option_type: "size", stock: nil, apply: false, out: $stdout)
    @product_arg = products.to_s.strip
    @size_names = sizes.to_s.split(",").map(&:strip).reject(&:empty?)
    @option_type_name = option_type
    @stock = stock.presence && Integer(stock)
    @apply = apply
    @out = out
  end

  def run
    abort_with("Give PRODUCTS=slug1,slug2 (or PRODUCTS=all).") if @product_arg.empty?

    option_type = Spree::OptionType.where("LOWER(name) = ?", @option_type_name.downcase).first
    abort_with("No option type called #{@option_type_name.inspect}.") unless option_type

    values = option_values_for(option_type)
    products = find_products

    say(@apply ? "Creating variants:" : "DRY RUN (nothing will be saved; add APPLY=1 to make changes):")
    products.each { |product| process(product, option_type, values) }
    say("Done.")
  end

  private

  def option_values_for(option_type)
    values = option_type.option_values.order(:position).to_a
    return values if @size_names.empty?

    missing = @size_names - values.map(&:name)
    abort_with("Unknown #{option_type.name} values: #{missing.join(', ')}.") if missing.any?
    values.select { |value| @size_names.include?(value.name) }
  end

  def find_products
    return Spree::Product.order(:name).to_a if @product_arg == "all"

    slugs = @product_arg.split(",").map(&:strip).reject(&:empty?)
    products = Spree::Product.where(slug: slugs).to_a
    missing = slugs - products.map(&:slug)
    abort_with("No product with slug: #{missing.join(', ')}.") if missing.any?
    products.sort_by { |product| slugs.index(product.slug) }
  end

  def process(product, option_type, values)
    say("\n#{product.name} (#{product.slug})")
    master = product.master

    Spree::Product.transaction do
      unless product.option_types.include?(option_type)
        say("  link option type #{option_type.name}")
        product.option_types << option_type if @apply
      end

      values.each do |value|
        if product.variants.joins(:option_values).exists?(spree_option_values: { id: value.id })
          say("  skip #{value.presentation}: variant already exists")
          next
        end

        sku = master.sku.present? ? "#{master.sku}-#{value.name}" : ""
        say("  add  #{value.presentation}  price #{master.price}  sku #{sku.presence || '(none)'}")
        next unless @apply

        variant = product.variants.create!(
          option_values: [ value ],
          sku: sku,
          price: master.price,
          cost_price: master.cost_price,
          cost_currency: master.cost_currency,
          weight: master.weight,
          height: master.height,
          width: master.width,
          depth: master.depth
        )
        set_stock(variant) if @stock
      end
    end
  end

  def set_stock(variant)
    variant.stock_items.each do |stock_item|
      stock_item.set_count_on_hand(@stock)
    end
  end

  def say(message)
    @out.puts(message)
  end

  def abort_with(message)
    raise ArgumentError, message
  end
end
