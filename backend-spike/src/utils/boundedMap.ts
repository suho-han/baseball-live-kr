/** A Map that drops its oldest entry once it holds `maxEntries`. */
export class BoundedMap<K, V> extends Map<K, V> {
  constructor(private readonly maxEntries: number) {
    super()
  }

  override set(key: K, value: V): this {
    this.delete(key)
    super.set(key, value)
    if (this.size > this.maxEntries) {
      const oldest = this.keys().next()
      if (!oldest.done) {
        this.delete(oldest.value)
      }
    }

    return this
  }
}
