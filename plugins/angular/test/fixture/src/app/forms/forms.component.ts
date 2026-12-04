import { Component, InputSignal, Input as DecoratedInput, input as signalInput, model as signalModel, output as signalOutput } from '@angular/core';
import * as ng from '@angular/core';

const ALIAS = 'fromConst';
const TEMPLATE_ALIAS = `fromTemplateConst` as const;

function input(value: number) {
  return value;
}

function Input(): PropertyDecorator {
  return () => {};
}

function makeInput() {
  return ng.input(0);
}

// The names and forms Angular's compiler resolves to its APIs, and the
// ones it doesn't.
@Component({ selector: 'app-forms', template: '' })
export class FormsComponent {
  renamedInput = signalInput(0);
  renamedModel = signalModel(0);
  renamedOutput = signalOutput<void>();
  @DecoratedInput() renamedDecorated = '';
  namespacedInput = ng.input(0);
  namespacedRequired = ng.input.required<number>();
  namespacedModel = ng.model(0);
  namespacedOutput = ng.output<void>();
  @ng.Input() namespacedDecorated = '';
  parenthesized = (signalInput(0));
  asserted = signalInput(0) as InputSignal<number>;
  @DecoratedInput() 'quoted-name' = '';
  @DecoratedInput(ALIAS) aliasedByConst = '';
  @DecoratedInput({ alias: TEMPLATE_ALIAS }) aliasedByTemplateConst = '';
  aliasedByTemplate = signalInput(0, { alias: `fromTemplate` });

  // Not inputs to Angular's compiler.
  satisfying = signalInput(0) satisfies InputSignal<number>;
  fromFunction = makeInput();
  declared!: InputSignal<number>;
  local = input(0);
  @Input() localDecorated = '';
  ['computed'] = signalInput(0);
}
