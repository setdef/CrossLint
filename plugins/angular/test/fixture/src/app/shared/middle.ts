import { Directive } from '@angular/core';
import { PackagedBase } from './packaged-base';

// A plain property in place of the base's input, which stays an input,
// since Angular's compiler adds each class's inputs to its base's.
@Directive()
export class Middle extends PackagedBase {
  override renamed = 'local';
}
