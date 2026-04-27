import { Injectable } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Observable } from 'rxjs';

export interface FoodBatch {
  id: string;
  donor_id: string;
  ngo_id: string | null;
  servings: number;
  status: string;
  description: string | null;
  pickup_lat: number | null;
  pickup_lng: number | null;
  expiry_timestamp: string;
  created_at: string;
}

export interface DashboardStats {
  active_batches: number;
  total_available_servings: number;
  completed_rescues: number;
  total_servings_rescued: number;
  in_transit: number;
  active_ngos: number;
  registered_donors: number;
}

export interface NGOLocation {
  ngo_id: string;
  current_lat: number;
  current_lng: number;
  last_ping_at: string;
}

export interface DispatchAlert {
  cluster_lat: number;
  cluster_lng: number;
  total_servings: number;
  batch_ids: string[];
  radius_km: number;
}

export interface ClusterCheckResponse {
  alerts_generated: number;
  alerts: DispatchAlert[];
}

export interface FoodLogPayload {
  donor_id: string;
  servings: number;
  expiry_hours: number;
  description?: string;
}

@Injectable({
  providedIn: 'root',
})
export class ApiService {
  private readonly baseUrl = 'http://localhost:8000/api';

  constructor(private http: HttpClient) {}

  // ---- Food Batches ----

  logFoodBatch(payload: FoodLogPayload): Observable<FoodBatch> {
    return this.http.post<FoodBatch>(`${this.baseUrl}/food/log`, payload);
  }

  getAvailableBatches(): Observable<FoodBatch[]> {
    return this.http.get<FoodBatch[]>(`${this.baseUrl}/food/available`);
  }

  // ---- Dashboard ----

  getDashboardStats(): Observable<DashboardStats> {
    return this.http.get<DashboardStats>(`${this.baseUrl}/dashboard/stats`);
  }

  // ---- NGO ----

  getNGOLocation(ngoId: string): Observable<NGOLocation> {
    return this.http.get<NGOLocation>(`${this.baseUrl}/ngo/${ngoId}/location`);
  }

  getAllNGOs(): Observable<NGOLocation[]> {
    return this.http.get<NGOLocation[]>(`${this.baseUrl}/ngo/all`);
  }

  // ---- Clustering ----

  checkClusters(): Observable<ClusterCheckResponse> {
    return this.http.post<ClusterCheckResponse>(
      `${this.baseUrl}/dispatch/check`,
      {}
    );
  }
}
