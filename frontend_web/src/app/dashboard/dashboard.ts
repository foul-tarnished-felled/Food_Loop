import { Component, OnInit, OnDestroy, signal } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import {
  ApiService,
  DashboardStats,
  FoodBatch,
  FoodLogPayload,
} from '../services/api.service';
import { Subject, takeUntil, interval, switchMap, startWith } from 'rxjs';

@Component({
  selector: 'app-dashboard',
  standalone: true,
  imports: [CommonModule, FormsModule],
  templateUrl: './dashboard.html',
  styleUrl: './dashboard.scss',
})
export class DashboardComponent implements OnInit, OnDestroy {
  private destroy$ = new Subject<void>();

  // Form fields
  donorId = signal('a1b2c3d4-0001-4000-8000-000000000001');
  servings = signal<number>(20);
  expiryHours = signal<number>(4);
  description = signal('');

  // State
  stats = signal<DashboardStats | null>(null);
  batches = signal<FoodBatch[]>([]);
  isSubmitting = signal(false);
  submitSuccess = signal(false);
  submitError = signal('');

  // Demo donor list
  donors = [
    { id: 'a1b2c3d4-0001-4000-8000-000000000001', name: 'Taj Catering Services' },
    { id: 'a1b2c3d4-0002-4000-8000-000000000002', name: 'Annapurna Meals' },
    { id: 'a1b2c3d4-0003-4000-8000-000000000003', name: 'Green Kitchen Co-op' },
    { id: 'a1b2c3d4-0004-4000-8000-000000000004', name: 'Bombay Tiffin Hub' },
    { id: 'a1b2c3d4-0005-4000-8000-000000000005', name: 'Sai Prasad Kitchen' },
  ];

  constructor(private api: ApiService) {}

  ngOnInit(): void {
    // Poll dashboard stats every 15 seconds
    interval(15000)
      .pipe(
        startWith(0),
        switchMap(() => this.api.getDashboardStats()),
        takeUntil(this.destroy$)
      )
      .subscribe({
        next: (s) => this.stats.set(s),
        error: () => {},
      });

    // Poll available batches every 15 seconds
    interval(15000)
      .pipe(
        startWith(0),
        switchMap(() => this.api.getAvailableBatches()),
        takeUntil(this.destroy$)
      )
      .subscribe({
        next: (b) => this.batches.set(b),
        error: () => {},
      });
  }

  ngOnDestroy(): void {
    this.destroy$.next();
    this.destroy$.complete();
  }

  submitBatch(): void {
    this.isSubmitting.set(true);
    this.submitSuccess.set(false);
    this.submitError.set('');

    const payload: FoodLogPayload = {
      donor_id: this.donorId(),
      servings: this.servings(),
      expiry_hours: this.expiryHours(),
      description: this.description() || undefined,
    };

    this.api.logFoodBatch(payload).subscribe({
      next: () => {
        this.isSubmitting.set(false);
        this.submitSuccess.set(true);
        this.servings.set(20);
        this.expiryHours.set(4);
        this.description.set('');

        // Refresh data
        this.api.getDashboardStats().subscribe((s) => this.stats.set(s));
        this.api.getAvailableBatches().subscribe((b) => this.batches.set(b));

        setTimeout(() => this.submitSuccess.set(false), 3000);
      },
      error: (err) => {
        this.isSubmitting.set(false);
        this.submitError.set(
          err?.error?.detail || 'Failed to log food batch. Check API connection.'
        );
        setTimeout(() => this.submitError.set(''), 5000);
      },
    });
  }

  getTimeRemaining(expiry: string): string {
    const diff = new Date(expiry).getTime() - Date.now();
    if (diff <= 0) return 'Expired';
    const hours = Math.floor(diff / 3600000);
    const minutes = Math.floor((diff % 3600000) / 60000);
    return `${hours}h ${minutes}m`;
  }

  getStatusClass(status: string): string {
    switch (status) {
      case 'AVAILABLE':
        return 'status-available';
      case 'IN_TRANSIT':
        return 'status-transit';
      case 'COMPLETED':
        return 'status-completed';
      case 'EXPIRED':
        return 'status-expired';
      default:
        return '';
    }
  }

  routeToNearestNgo(food: FoodBatch): void {
    if (!food.pickup_lat || !food.pickup_lng) {
      alert("This food batch doesn't have valid coordinates yet.");
      return;
    }

    this.api.getAllNGOs().subscribe({
      next: (ngos) => {
        if (!ngos || ngos.length === 0) {
          alert("No active NGOs found.");
          return;
        }

        let nearest = ngos[0];
        let minDist = this.getDist(food.pickup_lat!, food.pickup_lng!, nearest.current_lat, nearest.current_lng);

        for (let i = 1; i < ngos.length; i++) {
          const d = this.getDist(food.pickup_lat!, food.pickup_lng!, ngos[i].current_lat, ngos[i].current_lng);
          if (d < minDist) {
            minDist = d;
            nearest = ngos[i];
          }
        }

        // Open Google Maps Directions in a new tab
        const url = `https://www.google.com/maps/dir/?api=1&origin=${food.pickup_lat},${food.pickup_lng}&destination=${nearest.current_lat},${nearest.current_lng}&travelmode=driving`;
        window.open(url, '_blank');
      },
      error: () => alert("Could not fetch NGOs.")
    });
  }

  private getDist(lat1: number, lon1: number, lat2: number, lon2: number): number {
    const R = 6371; // Earth's radius in km
    const dLat = (lat2 - lat1) * Math.PI / 180;
    const dLon = (lon2 - lon1) * Math.PI / 180;
    const a = 
      Math.sin(dLat/2) * Math.sin(dLat/2) +
      Math.cos(lat1 * Math.PI / 180) * Math.cos(lat2 * Math.PI / 180) * 
      Math.sin(dLon/2) * Math.sin(dLon/2);
    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a));
    return R * c;
  }
}
