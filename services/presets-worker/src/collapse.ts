export interface AuthorRow {
  authorId: number;
  authorMore?: number;
}

export class AuthorCollapser<T extends AuthorRow> {
  private taken = new Map<number, number>();
  private hidden = new Map<number, number>();
  private last = new Map<number, T>();
  readonly items: T[] = [];

  constructor(
    private pageSize: number,
    private perAuthor: number,
  ) {}

  add(row: T): "added" | "hidden" | "full" {
    if (this.items.length >= this.pageSize) return "full";
    const count = this.taken.get(row.authorId) ?? 0;
    if (count < this.perAuthor) {
      this.taken.set(row.authorId, count + 1);
      this.items.push(row);
      if (count + 1 === this.perAuthor) this.last.set(row.authorId, row);
      return "added";
    }
    this.hidden.set(row.authorId, (this.hidden.get(row.authorId) ?? 0) + 1);
    return "hidden";
  }

  finish(): T[] {
    for (const [authorId, count] of this.hidden) {
      const row = this.last.get(authorId);
      if (row) row.authorMore = count;
    }
    return this.items;
  }
}
