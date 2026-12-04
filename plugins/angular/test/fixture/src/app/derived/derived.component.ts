import { Component, input } from '@angular/core';
import { Middle } from '@shared/middle';
import { WithMixin } from '@shared/mixins';

// A component whose bases are a mixin, a class of the project's, and a
// directive from a package's declaration file.
@Component({ selector: 'app-derived', template: '' })
export class DerivedComponent extends WithMixin(Middle) {
  own = input(0);
}
