import { Component } from '@angular/core';
import { makeBase } from '@shared/mixins';

// A component whose base is a class a function makes.
@Component({ selector: 'app-made', template: '' })
export class MadeComponent extends makeBase() {}
