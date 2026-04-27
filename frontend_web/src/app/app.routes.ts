import { Routes } from '@angular/router';
import { DashboardComponent } from './dashboard/dashboard';
import { MapTrackerComponent } from './map-tracker/map-tracker';

export const routes: Routes = [
  { path: '', redirectTo: 'dashboard', pathMatch: 'full' },
  { path: 'dashboard', component: DashboardComponent },
  { path: 'map', component: MapTrackerComponent },
];
