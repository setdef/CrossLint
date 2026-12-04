import { Input } from '@angular/core';

type Constructor<T = object> = new (...args: any[]) => T;

// Classes made by functions, whose members Angular's compiler doesn't
// read, since it compiles class declarations alone.
export function WithMixin<T extends Constructor>(Base: T) {
  return class extends Base {
    @Input() mixed = '';
  };
}

export function makeBase() {
  return class {
    @Input() made = '';
  };
}
