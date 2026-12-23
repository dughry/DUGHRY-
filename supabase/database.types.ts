// Generated from the live DUGHRY Supabase public schema on 2026-12-23.
// Reference snapshot only; do not apply as a migration.

export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "17.1"
  }
  public: {
    Tables: {
      clothing_commission_settings: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          singleton: boolean
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate?: number
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: []
      }
      clothing_provider_commission_rates: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          provider_id: string
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate?: number
          provider_id: string
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          provider_id?: string
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "clothing_provider_commission_rates_provider_id_fkey"
            columns: ["provider_id"]
            isOneToOne: true
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      customer_addresses: {
        Row: {
          address_text: string
          center_ar: string
          created_at: string
          governorate_ar: string
          id: string
          is_default: boolean
          label: string
          latitude: number | null
          longitude: number | null
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          address_text: string
          center_ar?: string
          created_at?: string
          governorate_ar: string
          id?: string
          is_default?: boolean
          label?: string
          latitude?: number | null
          longitude?: number | null
          updated_at?: string
          user_id: string
        }
        Update: {
          address_text?: string
          center_ar?: string
          created_at?: string
          governorate_ar?: string
          id?: string
          is_default?: boolean
          label?: string
          latitude?: number | null
          longitude?: number | null
          updated_at?: string
          user_id?: string
        }
        Relationships: []
      }
      customer_cart_items: {
        Row: {
          category_id: string
          created_at: string
          id: string
          product_id: string
          product_name: string
          product_snapshot: NonNullable<Json>
          quantity: number
          unit_price: number
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          category_id?: string
          created_at?: string
          id?: string
          product_id: string
          product_name: string
          product_snapshot?: NonNullable<Json>
          quantity: number
          unit_price: number
          updated_at?: string
          user_id: string
        }
        Update: {
          category_id?: string
          created_at?: string
          id?: string
          product_id?: string
          product_name?: string
          product_snapshot?: NonNullable<Json>
          quantity?: number
          unit_price?: number
          updated_at?: string
          user_id?: string
        }
        Relationships: []
      }
      customer_order_events: {
        Row: {
          actor_role: string
          actor_user_id: string | null
          created_at: string
          event_type: string
          id: number
          new_values: NonNullable<Json>
          note: string
          old_values: NonNullable<Json>
          order_id: string
        }
        ComputedFields: never
        Insert: {
          actor_role: string
          actor_user_id?: string | null
          created_at?: string
          event_type: string
          id?: never
          new_values?: NonNullable<Json>
          note?: string
          old_values?: NonNullable<Json>
          order_id: string
        }
        Update: {
          actor_role?: string
          actor_user_id?: string | null
          created_at?: string
          event_type?: string
          id?: never
          new_values?: NonNullable<Json>
          note?: string
          old_values?: NonNullable<Json>
          order_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "customer_order_events_order_id_fkey"
            columns: ["order_id"]
            isOneToOne: false
            referencedRelation: "customer_orders"
            referencedColumns: ["order_id"]
          },
        ]
      }
      customer_order_items: {
        Row: {
          assigned_provider_id: string | null
          category_id: string
          created_at: string
          id: string
          line_total: number | null
          order_id: string
          product_id: string
          product_name: string
          quantity: number
          unit_price: number
        }
        ComputedFields: never
        Insert: {
          assigned_provider_id?: string | null
          category_id?: string
          created_at?: string
          id?: string
          line_total?: never
          order_id: string
          product_id: string
          product_name: string
          quantity: number
          unit_price: number
        }
        Update: {
          assigned_provider_id?: string | null
          category_id?: string
          created_at?: string
          id?: string
          line_total?: never
          order_id?: string
          product_id?: string
          product_name?: string
          quantity?: number
          unit_price?: number
        }
        Relationships: [
          {
            foreignKeyName: "customer_order_items_assigned_provider_id_fkey"
            columns: ["assigned_provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "customer_order_items_order_id_fkey"
            columns: ["order_id"]
            isOneToOne: false
            referencedRelation: "customer_orders"
            referencedColumns: ["order_id"]
          },
        ]
      }
      customer_order_reviews: {
        Row: {
          created_at: string
          customer_user_id: string
          order_id: string
          provider_id: string
          rating: number
          review_text: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          customer_user_id: string
          order_id: string
          provider_id: string
          rating: number
          review_text?: string
        }
        Update: {
          created_at?: string
          customer_user_id?: string
          order_id?: string
          provider_id?: string
          rating?: number
          review_text?: string
        }
        Relationships: [
          {
            foreignKeyName: "customer_order_reviews_order_id_fkey"
            columns: ["order_id"]
            isOneToOne: true
            referencedRelation: "customer_orders"
            referencedColumns: ["order_id"]
          },
          {
            foreignKeyName: "customer_order_reviews_provider_id_fkey"
            columns: ["provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      customer_orders: {
        Row: {
          address_text: string | null
          admin_approval_status: string
          assigned_provider_id: string | null
          commission_amount: number
          commission_rate: number
          created_at: string
          customer_full_name: string | null
          customer_paid_at: string | null
          customer_phone: string | null
          customer_received_at: string | null
          customer_service_confirmed_at: string | null
          customer_user_id: string | null
          delivery_status: string
          dughry_commission_receipt_note: string | null
          dughry_commission_received_amount: number
          dughry_commission_received_at: string | null
          governorate_ar: string
          latitude: number | null
          longitude: number | null
          merchant_paid_at: string | null
          order_id: string
          payment_method: string
          payment_status: string
          preparation_status: string
          provider_confirmation_status: string
          service_booking_status: string | null
          service_cancellation_reason: string | null
          service_completed_at: string | null
          service_mode: string | null
          service_notes: string | null
          service_provider_confirmed_at: string | null
          service_scheduled_at: string | null
          service_started_at: string | null
          status_text: string
          summary_text: string
          total_amount: number
        }
        ComputedFields: never
        Insert: {
          address_text?: string | null
          admin_approval_status?: string
          assigned_provider_id?: string | null
          commission_amount?: number
          commission_rate?: number
          created_at?: string
          customer_full_name?: string | null
          customer_paid_at?: string | null
          customer_phone?: string | null
          customer_received_at?: string | null
          customer_service_confirmed_at?: string | null
          customer_user_id?: string | null
          delivery_status?: string
          dughry_commission_receipt_note?: string | null
          dughry_commission_received_amount?: number
          dughry_commission_received_at?: string | null
          governorate_ar: string
          latitude?: number | null
          longitude?: number | null
          merchant_paid_at?: string | null
          order_id: string
          payment_method?: string
          payment_status?: string
          preparation_status?: string
          provider_confirmation_status?: string
          service_booking_status?: string | null
          service_cancellation_reason?: string | null
          service_completed_at?: string | null
          service_mode?: string | null
          service_notes?: string | null
          service_provider_confirmed_at?: string | null
          service_scheduled_at?: string | null
          service_started_at?: string | null
          status_text?: string
          summary_text: string
          total_amount: number
        }
        Update: {
          address_text?: string | null
          admin_approval_status?: string
          assigned_provider_id?: string | null
          commission_amount?: number
          commission_rate?: number
          created_at?: string
          customer_full_name?: string | null
          customer_paid_at?: string | null
          customer_phone?: string | null
          customer_received_at?: string | null
          customer_service_confirmed_at?: string | null
          customer_user_id?: string | null
          delivery_status?: string
          dughry_commission_receipt_note?: string | null
          dughry_commission_received_amount?: number
          dughry_commission_received_at?: string | null
          governorate_ar?: string
          latitude?: number | null
          longitude?: number | null
          merchant_paid_at?: string | null
          order_id?: string
          payment_method?: string
          payment_status?: string
          preparation_status?: string
          provider_confirmation_status?: string
          service_booking_status?: string | null
          service_cancellation_reason?: string | null
          service_completed_at?: string | null
          service_mode?: string | null
          service_notes?: string | null
          service_provider_confirmed_at?: string | null
          service_scheduled_at?: string | null
          service_started_at?: string | null
          status_text?: string
          summary_text?: string
          total_amount?: number
        }
        Relationships: [
          {
            foreignKeyName: "customer_orders_assigned_provider_id_fkey"
            columns: ["assigned_provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      customer_profiles: {
        Row: {
          account_status: string
          center_ar: string
          country_ar: string
          created_at: string
          full_name: string
          governorate_ar: string
          phone: string
          profile_image_path: string | null
          updated_at: string
          user_id: string
          workplace_text: string
        }
        ComputedFields: never
        Insert: {
          account_status?: string
          center_ar?: string
          country_ar?: string
          created_at?: string
          full_name: string
          governorate_ar?: string
          phone?: string
          profile_image_path?: string | null
          updated_at?: string
          user_id: string
          workplace_text?: string
        }
        Update: {
          account_status?: string
          center_ar?: string
          country_ar?: string
          created_at?: string
          full_name?: string
          governorate_ar?: string
          phone?: string
          profile_image_path?: string | null
          updated_at?: string
          user_id?: string
          workplace_text?: string
        }
        Relationships: []
      }
      department_admin_assignments: {
        Row: {
          created_at: string
          created_by: string | null
          department_key: string
          is_active: boolean
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          department_key: string
          is_active?: boolean
          updated_at?: string
          user_id: string
        }
        Update: {
          created_at?: string
          created_by?: string | null
          department_key?: string
          is_active?: boolean
          updated_at?: string
          user_id?: string
        }
        Relationships: []
      }
      dughry_commission_settings: {
        Row: {
          default_rate: number
          singleton: boolean
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          default_rate?: number
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          default_rate?: number
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: []
      }
      electrical_appliances_commission_settings: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          singleton: boolean
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate?: number
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: []
      }
      electrical_appliances_provider_commission_rates: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          provider_id: string
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate?: number
          provider_id: string
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          provider_id?: string
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "electrical_appliances_provider_commission_rates_provider_id_fke"
            columns: ["provider_id"]
            isOneToOne: true
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      fcm_device_tokens: {
        Row: {
          fcm_token: string
          id: number
          platform: string
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          fcm_token: string
          id?: number
          platform?: string
          updated_at?: string
          user_id: string
        }
        Update: {
          fcm_token?: string
          id?: number
          platform?: string
          updated_at?: string
          user_id?: string
        }
        Relationships: []
      }
      home_tools_commission_settings: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          singleton: boolean
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate?: number
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: []
      }
      home_tools_provider_commission_rates: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          provider_id: string
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate?: number
          provider_id: string
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          provider_id?: string
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "home_tools_provider_commission_rates_provider_id_fkey"
            columns: ["provider_id"]
            isOneToOne: true
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      homepage_ads: {
        Row: {
          created_at: string
          created_by: string | null
          id: string
          image_url: string
          is_active: boolean
          provider_request_id: string | null
          slot: number
          sort_order: number
          subtitle: string
          target_phone: string
          target_provider_id: string | null
          title: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          id?: string
          image_url?: string
          is_active?: boolean
          provider_request_id?: string | null
          slot: number
          sort_order?: number
          subtitle?: string
          target_phone?: string
          target_provider_id?: string | null
          title: string
          updated_at?: string
        }
        Update: {
          created_at?: string
          created_by?: string | null
          id?: string
          image_url?: string
          is_active?: boolean
          provider_request_id?: string | null
          slot?: number
          sort_order?: number
          subtitle?: string
          target_phone?: string
          target_provider_id?: string | null
          title?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "homepage_ads_provider_request_id_fkey"
            columns: ["provider_request_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      in_app_notifications: {
        Row: {
          audience: string
          body: string
          created_at: string
          entity_id: string
          entity_table: string
          event_type: string
          id: number
          is_read: boolean
          metadata: NonNullable<Json>
          recipient_user_id: string | null
          title: string
        }
        ComputedFields: never
        Insert: {
          audience?: string
          body?: string
          created_at?: string
          entity_id: string
          entity_table: string
          event_type: string
          id?: never
          is_read?: boolean
          metadata?: NonNullable<Json>
          recipient_user_id?: string | null
          title: string
        }
        Update: {
          audience?: string
          body?: string
          created_at?: string
          entity_id?: string
          entity_table?: string
          event_type?: string
          id?: never
          is_read?: boolean
          metadata?: NonNullable<Json>
          recipient_user_id?: string | null
          title?: string
        }
        Relationships: []
      }
      market_listings: {
        Row: {
          category: string
          created_at: string
          description: string
          governorate_ar: string
          id: string
          image_url: string | null
          image_url_2: string | null
          owner_user_id: string | null
          payment_fee_amount: number
          payment_proof_path: string | null
          payment_reviewed_at: string | null
          payment_reviewed_by: string | null
          payment_status: string
          price: number
          seller_name: string
          seller_phone: string
          status: string
          title: string
        }
        ComputedFields: never
        Insert: {
          category?: string
          created_at?: string
          description?: string
          governorate_ar?: string
          id: string
          image_url?: string | null
          image_url_2?: string | null
          owner_user_id?: string | null
          payment_fee_amount?: number
          payment_proof_path?: string | null
          payment_reviewed_at?: string | null
          payment_reviewed_by?: string | null
          payment_status?: string
          price: number
          seller_name: string
          seller_phone: string
          status?: string
          title: string
        }
        Update: {
          category?: string
          created_at?: string
          description?: string
          governorate_ar?: string
          id?: string
          image_url?: string | null
          image_url_2?: string | null
          owner_user_id?: string | null
          payment_fee_amount?: number
          payment_proof_path?: string | null
          payment_reviewed_at?: string | null
          payment_reviewed_by?: string | null
          payment_status?: string
          price?: number
          seller_name?: string
          seller_phone?: string
          status?: string
          title?: string
        }
        Relationships: []
      }
      marketplace_fee_ledger: {
        Row: {
          amount: number
          id: string
          listing_id: string
          owner_user_id: string
          payment_method: string
          payment_proof_path: string | null
          seller_name: string
          verified_at: string
          verified_by: string | null
        }
        ComputedFields: never
        Insert: {
          amount: number
          id?: string
          listing_id: string
          owner_user_id: string
          payment_method?: string
          payment_proof_path?: string | null
          seller_name?: string
          verified_at?: string
          verified_by?: string | null
        }
        Update: {
          amount?: number
          id?: string
          listing_id?: string
          owner_user_id?: string
          payment_method?: string
          payment_proof_path?: string | null
          seller_name?: string
          verified_at?: string
          verified_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "marketplace_fee_ledger_listing_id_fkey"
            columns: ["listing_id"]
            isOneToOne: true
            referencedRelation: "market_listings"
            referencedColumns: ["id"]
          },
        ]
      }
      marketplace_messages: {
        Row: {
          body: string
          created_at: string
          id: string
          request_id: string
          sender_user_id: string
        }
        ComputedFields: never
        Insert: {
          body: string
          created_at?: string
          id?: string
          request_id: string
          sender_user_id: string
        }
        Update: {
          body?: string
          created_at?: string
          id?: string
          request_id?: string
          sender_user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "marketplace_messages_request_id_fkey"
            columns: ["request_id"]
            isOneToOne: false
            referencedRelation: "marketplace_purchase_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      marketplace_purchase_requests: {
        Row: {
          accepted_at: string | null
          buyer_confirmed_at: string | null
          buyer_user_id: string
          completed_at: string | null
          created_at: string
          id: string
          listing_id: string
          seller_confirmed_at: string | null
          seller_user_id: string
          status: string
        }
        ComputedFields: never
        Insert: {
          accepted_at?: string | null
          buyer_confirmed_at?: string | null
          buyer_user_id: string
          completed_at?: string | null
          created_at?: string
          id?: string
          listing_id: string
          seller_confirmed_at?: string | null
          seller_user_id: string
          status?: string
        }
        Update: {
          accepted_at?: string | null
          buyer_confirmed_at?: string | null
          buyer_user_id?: string
          completed_at?: string | null
          created_at?: string
          id?: string
          listing_id?: string
          seller_confirmed_at?: string | null
          seller_user_id?: string
          status?: string
        }
        Relationships: [
          {
            foreignKeyName: "marketplace_purchase_requests_listing_id_fkey"
            columns: ["listing_id"]
            isOneToOne: false
            referencedRelation: "market_listings"
            referencedColumns: ["id"]
          },
        ]
      }
      marketplace_reports: {
        Row: {
          created_at: string
          details: string
          id: string
          listing_id: string
          reason: string
          reporter_user_id: string
          request_id: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          status: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          details?: string
          id?: string
          listing_id: string
          reason: string
          reporter_user_id: string
          request_id?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
        }
        Update: {
          created_at?: string
          details?: string
          id?: string
          listing_id?: string
          reason?: string
          reporter_user_id?: string
          request_id?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
        }
        Relationships: [
          {
            foreignKeyName: "marketplace_reports_listing_id_fkey"
            columns: ["listing_id"]
            isOneToOne: false
            referencedRelation: "market_listings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "marketplace_reports_request_id_fkey"
            columns: ["request_id"]
            isOneToOne: false
            referencedRelation: "marketplace_purchase_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      provider_catalog_items: {
        Row: {
          category_key: string
          created_at: string
          description: string
          id: string
          image_url: string | null
          name: string
          price: number
          provider_id: string
          status: string
          unit_label: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          category_key: string
          created_at?: string
          description?: string
          id?: string
          image_url?: string | null
          name: string
          price: number
          provider_id: string
          status?: string
          unit_label?: string
          updated_at?: string
        }
        Update: {
          category_key?: string
          created_at?: string
          description?: string
          id?: string
          image_url?: string | null
          name?: string
          price?: number
          provider_id?: string
          status?: string
          unit_label?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "provider_catalog_items_provider_id_fkey"
            columns: ["provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      provider_commission_rates: {
        Row: {
          provider_id: string
          rate: number
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          provider_id: string
          rate: number
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          provider_id?: string
          rate?: number
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "provider_commission_rates_provider_id_fkey"
            columns: ["provider_id"]
            isOneToOne: true
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      provider_directory: {
        Row: {
          business_image_path: string | null
          category_key: string
          center_ar: string
          display_name: string
          governorate_ar: string
          primary_detail: string
          profile_image_path: string | null
          provider_id: string
          role: string
          status: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          business_image_path?: string | null
          category_key: string
          center_ar?: string
          display_name: string
          governorate_ar?: string
          primary_detail?: string
          profile_image_path?: string | null
          provider_id: string
          role: string
          status?: string
          updated_at?: string
        }
        Update: {
          business_image_path?: string | null
          category_key?: string
          center_ar?: string
          display_name?: string
          governorate_ar?: string
          primary_detail?: string
          profile_image_path?: string | null
          provider_id?: string
          role?: string
          status?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "provider_directory_provider_id_fkey"
            columns: ["provider_id"]
            isOneToOne: true
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      provider_financial_closings: {
        Row: {
          closed_at: string
          closed_by: string | null
          completed_orders: number
          confirmed_paid_dughry_commission_total: number
          confirmed_paid_orders: number
          confirmed_paid_service_value_total: number
          dughry_commission_total: number
          failed_dughry_commission_total: number
          failed_payment_orders: number
          failed_service_value_total: number
          id: string
          period_end: string
          period_start: string
          period_type: string
          provider_id: string
          provider_name: string
          provider_role: string
          service_value_total: number
          unpaid_dughry_commission_total: number
          unpaid_orders: number
          unpaid_service_value_total: number
        }
        ComputedFields: never
        Insert: {
          closed_at?: string
          closed_by?: string | null
          completed_orders?: number
          confirmed_paid_dughry_commission_total?: number
          confirmed_paid_orders?: number
          confirmed_paid_service_value_total?: number
          dughry_commission_total?: number
          failed_dughry_commission_total?: number
          failed_payment_orders?: number
          failed_service_value_total?: number
          id?: string
          period_end: string
          period_start: string
          period_type: string
          provider_id: string
          provider_name?: string
          provider_role?: string
          service_value_total?: number
          unpaid_dughry_commission_total?: number
          unpaid_orders?: number
          unpaid_service_value_total?: number
        }
        Update: {
          closed_at?: string
          closed_by?: string | null
          completed_orders?: number
          confirmed_paid_dughry_commission_total?: number
          confirmed_paid_orders?: number
          confirmed_paid_service_value_total?: number
          dughry_commission_total?: number
          failed_dughry_commission_total?: number
          failed_payment_orders?: number
          failed_service_value_total?: number
          id?: string
          period_end?: string
          period_start?: string
          period_type?: string
          provider_id?: string
          provider_name?: string
          provider_role?: string
          service_value_total?: number
          unpaid_dughry_commission_total?: number
          unpaid_orders?: number
          unpaid_service_value_total?: number
        }
        Relationships: []
      }
      provider_financial_ledger: {
        Row: {
          completed_at: string
          created_at: string
          customer_full_name: string
          dughry_amount: number
          dughry_rate: number
          governorate_ar: string
          id: string
          items_snapshot: NonNullable<Json>
          order_created_at: string | null
          order_id: string
          provider_id: string
          provider_name: string
          provider_role: string
          service_summary: string
          service_value: number
        }
        ComputedFields: never
        Insert: {
          completed_at: string
          created_at?: string
          customer_full_name?: string
          dughry_amount: number
          dughry_rate: number
          governorate_ar?: string
          id?: string
          items_snapshot?: NonNullable<Json>
          order_created_at?: string | null
          order_id: string
          provider_id: string
          provider_name: string
          provider_role: string
          service_summary?: string
          service_value: number
        }
        Update: {
          completed_at?: string
          created_at?: string
          customer_full_name?: string
          dughry_amount?: number
          dughry_rate?: number
          governorate_ar?: string
          id?: string
          items_snapshot?: NonNullable<Json>
          order_created_at?: string | null
          order_id?: string
          provider_id?: string
          provider_name?: string
          provider_role?: string
          service_summary?: string
          service_value?: number
        }
        Relationships: []
      }
      provider_profile_change_requests: {
        Row: {
          id: string
          provider_request_id: string
          provider_user_id: string
          rejection_reason: string | null
          requested_changes: NonNullable<Json>
          reviewed_at: string | null
          reviewed_by: string | null
          status: string
          submitted_at: string
        }
        ComputedFields: never
        Insert: {
          id?: string
          provider_request_id: string
          provider_user_id: string
          rejection_reason?: string | null
          requested_changes: NonNullable<Json>
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          submitted_at?: string
        }
        Update: {
          id?: string
          provider_request_id?: string
          provider_user_id?: string
          rejection_reason?: string | null
          requested_changes?: NonNullable<Json>
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          submitted_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "provider_profile_change_requests_provider_request_id_fkey"
            columns: ["provider_request_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      registration_requests: {
        Row: {
          accepted_at: string | null
          accepted_contract: boolean
          accepted_contract_text: string | null
          address_or_center: string
          business_image_path: string | null
          contract_version: string | null
          created_at: string
          email: string | null
          full_name: string
          governorate_ar: string
          grace_period_days: number
          id: string
          phone: string
          primary_detail: string
          profile_image_path: string | null
          provider_type: string | null
          role: string
          secondary_detail: string
          status: string
          store_name: string | null
          transport_details: NonNullable<Json>
          user_id: string | null
        }
        ComputedFields: never
        Insert: {
          accepted_at?: string | null
          accepted_contract?: boolean
          accepted_contract_text?: string | null
          address_or_center?: string
          business_image_path?: string | null
          contract_version?: string | null
          created_at?: string
          email?: string | null
          full_name: string
          governorate_ar?: string
          grace_period_days?: number
          id: string
          phone: string
          primary_detail?: string
          profile_image_path?: string | null
          provider_type?: string | null
          role: string
          secondary_detail?: string
          status?: string
          store_name?: string | null
          transport_details?: NonNullable<Json>
          user_id?: string | null
        }
        Update: {
          accepted_at?: string | null
          accepted_contract?: boolean
          accepted_contract_text?: string | null
          address_or_center?: string
          business_image_path?: string | null
          contract_version?: string | null
          created_at?: string
          email?: string | null
          full_name?: string
          governorate_ar?: string
          grace_period_days?: number
          id?: string
          phone?: string
          primary_detail?: string
          profile_image_path?: string | null
          provider_type?: string | null
          role?: string
          secondary_detail?: string
          status?: string
          store_name?: string | null
          transport_details?: NonNullable<Json>
          user_id?: string | null
        }
        Relationships: []
      }
      restaurant_commission_history: {
        Row: {
          changed_at: string
          changed_by: string | null
          commission_enabled: boolean
          commission_rate: number
          effective_at: string | null
          id: number
          note: string | null
        }
        ComputedFields: never
        Insert: {
          changed_at?: string
          changed_by?: string | null
          commission_enabled: boolean
          commission_rate: number
          effective_at?: string | null
          id?: never
          note?: string | null
        }
        Update: {
          changed_at?: string
          changed_by?: string | null
          commission_enabled?: boolean
          commission_rate?: number
          effective_at?: string | null
          id?: never
          note?: string | null
        }
        Relationships: []
      }
      restaurant_commission_settings: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          effective_at: string | null
          singleton: boolean
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate?: number
          effective_at?: string | null
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          effective_at?: string | null
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: []
      }
      spare_parts_commission_settings: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          singleton: boolean
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate?: number
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: []
      }
      spare_parts_provider_commission_rates: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          provider_id: string
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate?: number
          provider_id: string
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          provider_id?: string
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "spare_parts_provider_commission_rates_provider_id_fkey"
            columns: ["provider_id"]
            isOneToOne: true
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      supermarket_commission_history: {
        Row: {
          changed_at: string
          changed_by: string | null
          commission_enabled: boolean
          commission_rate: number
          effective_at: string | null
          id: number
          note: string | null
          provider_id: string | null
          scope: string
        }
        ComputedFields: never
        Insert: {
          changed_at?: string
          changed_by?: string | null
          commission_enabled: boolean
          commission_rate: number
          effective_at?: string | null
          id?: never
          note?: string | null
          provider_id?: string | null
          scope: string
        }
        Update: {
          changed_at?: string
          changed_by?: string | null
          commission_enabled?: boolean
          commission_rate?: number
          effective_at?: string | null
          id?: never
          note?: string | null
          provider_id?: string | null
          scope?: string
        }
        Relationships: []
      }
      supermarket_commission_ledger: {
        Row: {
          commission_amount: number
          commission_rate: number
          completed_at: string
          order_id: string
          order_total: number
          provider_id: string | null
          provider_name: string
          recorded_at: string
        }
        ComputedFields: never
        Insert: {
          commission_amount?: number
          commission_rate?: number
          completed_at?: string
          order_id: string
          order_total?: number
          provider_id?: string | null
          provider_name?: string
          recorded_at?: string
        }
        Update: {
          commission_amount?: number
          commission_rate?: number
          completed_at?: string
          order_id?: string
          order_total?: number
          provider_id?: string | null
          provider_name?: string
          recorded_at?: string
        }
        Relationships: []
      }
      supermarket_commission_settings: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          effective_at: string | null
          singleton: boolean
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate?: number
          effective_at?: string | null
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          effective_at?: string | null
          singleton?: boolean
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: []
      }
      supermarket_provider_commission_rates: {
        Row: {
          commission_enabled: boolean
          commission_rate: number
          effective_at: string | null
          provider_id: string
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_enabled?: boolean
          commission_rate: number
          effective_at?: string | null
          provider_id: string
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_enabled?: boolean
          commission_rate?: number
          effective_at?: string | null
          provider_id?: string
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "supermarket_provider_commission_rates_provider_id_fkey"
            columns: ["provider_id"]
            isOneToOne: true
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      transport_commission_rate_history: {
        Row: {
          agreed_at: string | null
          agreement_note: string
          created_at: string
          created_by: string
          driver_provider_id: string
          effective_at: string
          id: string
          rate_percent: number
        }
        ComputedFields: never
        Insert: {
          agreed_at?: string | null
          agreement_note?: string
          created_at?: string
          created_by: string
          driver_provider_id: string
          effective_at?: string
          id?: string
          rate_percent: number
        }
        Update: {
          agreed_at?: string | null
          agreement_note?: string
          created_at?: string
          created_by?: string
          driver_provider_id?: string
          effective_at?: string
          id?: string
          rate_percent?: number
        }
        Relationships: [
          {
            foreignKeyName: "transport_commission_rate_history_driver_provider_id_fkey"
            columns: ["driver_provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      transport_driver_locations: {
        Row: {
          accuracy_meters: number | null
          driver_provider_id: string
          driver_user_id: string
          heading: number | null
          latitude: number
          longitude: number
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          accuracy_meters?: number | null
          driver_provider_id: string
          driver_user_id: string
          heading?: number | null
          latitude: number
          longitude: number
          updated_at?: string
        }
        Update: {
          accuracy_meters?: number | null
          driver_provider_id?: string
          driver_user_id?: string
          heading?: number | null
          latitude?: number
          longitude?: number
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "transport_driver_locations_driver_provider_id_fkey"
            columns: ["driver_provider_id"]
            isOneToOne: true
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      transport_driver_restriction_events: {
        Row: {
          action: string
          actor_user_id: string | null
          created_at: string
          driver_provider_id: string
          id: number
          reason: string
        }
        ComputedFields: never
        Insert: {
          action: string
          actor_user_id?: string | null
          created_at?: string
          driver_provider_id: string
          id?: never
          reason?: string
        }
        Update: {
          action?: string
          actor_user_id?: string | null
          created_at?: string
          driver_provider_id?: string
          id?: never
          reason?: string
        }
        Relationships: [
          {
            foreignKeyName: "transport_driver_restriction_events_driver_provider_id_fkey"
            columns: ["driver_provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      transport_driver_restrictions: {
        Row: {
          driver_provider_id: string
          is_restricted: boolean
          reason: string
          reinstated_at: string | null
          reinstated_by: string | null
          restricted_at: string | null
          restricted_by: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          driver_provider_id: string
          is_restricted?: boolean
          reason?: string
          reinstated_at?: string | null
          reinstated_by?: string | null
          restricted_at?: string | null
          restricted_by?: string | null
          updated_at?: string
        }
        Update: {
          driver_provider_id?: string
          is_restricted?: boolean
          reason?: string
          reinstated_at?: string | null
          reinstated_by?: string | null
          restricted_at?: string | null
          restricted_by?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "transport_driver_restrictions_driver_provider_id_fkey"
            columns: ["driver_provider_id"]
            isOneToOne: true
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      transport_payment_submissions: {
        Row: {
          admin_note: string
          amount_confirmed: number
          amount_submitted: number
          driver_note: string
          driver_provider_id: string
          driver_user_id: string
          id: string
          payment_channel: string
          proof_path: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          status: string
          submitted_at: string
          transaction_reference: string
        }
        ComputedFields: never
        Insert: {
          admin_note?: string
          amount_confirmed?: number
          amount_submitted: number
          driver_note?: string
          driver_provider_id: string
          driver_user_id: string
          id?: string
          payment_channel: string
          proof_path?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          submitted_at?: string
          transaction_reference?: string
        }
        Update: {
          admin_note?: string
          amount_confirmed?: number
          amount_submitted?: number
          driver_note?: string
          driver_provider_id?: string
          driver_user_id?: string
          id?: string
          payment_channel?: string
          proof_path?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          submitted_at?: string
          transaction_reference?: string
        }
        Relationships: [
          {
            foreignKeyName: "transport_payment_submissions_driver_provider_id_fkey"
            columns: ["driver_provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      transport_period_close_lines: {
        Row: {
          close_id: string
          commission_total: number
          driver_provider_id: string
          fare_total: number
          id: number
          outstanding_total: number
          paid_total: number
          rides_count: number
        }
        ComputedFields: never
        Insert: {
          close_id: string
          commission_total: number
          driver_provider_id: string
          fare_total: number
          id?: never
          outstanding_total: number
          paid_total: number
          rides_count: number
        }
        Update: {
          close_id?: string
          commission_total?: number
          driver_provider_id?: string
          fare_total?: number
          id?: never
          outstanding_total?: number
          paid_total?: number
          rides_count?: number
        }
        Relationships: [
          {
            foreignKeyName: "transport_period_close_lines_close_id_fkey"
            columns: ["close_id"]
            isOneToOne: false
            referencedRelation: "transport_period_closes"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "transport_period_close_lines_driver_provider_id_fkey"
            columns: ["driver_provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
      transport_period_closes: {
        Row: {
          closed_at: string
          closed_by: string
          id: string
          period_end: string
          period_start: string
          period_type: string
        }
        ComputedFields: never
        Insert: {
          closed_at?: string
          closed_by: string
          id?: string
          period_end: string
          period_start: string
          period_type: string
        }
        Update: {
          closed_at?: string
          closed_by?: string
          id?: string
          period_end?: string
          period_start?: string
          period_type?: string
        }
        Relationships: []
      }
      transport_ride_accounting: {
        Row: {
          commission_amount: number
          commission_rate: number
          completed_at: string
          created_at: string
          driver_provider_id: string
          driver_user_id: string
          fare_collected: number
          passenger_name: string
          ride_id: string
        }
        ComputedFields: never
        Insert: {
          commission_amount: number
          commission_rate: number
          completed_at: string
          created_at?: string
          driver_provider_id: string
          driver_user_id: string
          fare_collected: number
          passenger_name?: string
          ride_id: string
        }
        Update: {
          commission_amount?: number
          commission_rate?: number
          completed_at?: string
          created_at?: string
          driver_provider_id?: string
          driver_user_id?: string
          fare_collected?: number
          passenger_name?: string
          ride_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "transport_ride_accounting_driver_provider_id_fkey"
            columns: ["driver_provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "transport_ride_accounting_ride_id_fkey"
            columns: ["ride_id"]
            isOneToOne: true
            referencedRelation: "transport_rides"
            referencedColumns: ["id"]
          },
        ]
      }
      transport_ride_events: {
        Row: {
          actor_role: string
          actor_user_id: string | null
          created_at: string
          details: NonNullable<Json>
          event_type: string
          id: number
          ride_id: string
        }
        ComputedFields: never
        Insert: {
          actor_role: string
          actor_user_id?: string | null
          created_at?: string
          details?: NonNullable<Json>
          event_type: string
          id?: never
          ride_id: string
        }
        Update: {
          actor_role?: string
          actor_user_id?: string | null
          created_at?: string
          details?: NonNullable<Json>
          event_type?: string
          id?: never
          ride_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "transport_ride_events_ride_id_fkey"
            columns: ["ride_id"]
            isOneToOne: false
            referencedRelation: "transport_rides"
            referencedColumns: ["id"]
          },
        ]
      }
      transport_ride_offers: {
        Row: {
          created_at: string
          driver_provider_id: string
          driver_user_id: string
          id: string
          message: string
          offered_fare: number
          ride_id: string
          status: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          driver_provider_id: string
          driver_user_id: string
          id?: string
          message?: string
          offered_fare: number
          ride_id: string
          status?: string
          updated_at?: string
        }
        Update: {
          created_at?: string
          driver_provider_id?: string
          driver_user_id?: string
          id?: string
          message?: string
          offered_fare?: number
          ride_id?: string
          status?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "transport_ride_offers_driver_provider_id_fkey"
            columns: ["driver_provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "transport_ride_offers_ride_id_fkey"
            columns: ["ride_id"]
            isOneToOne: false
            referencedRelation: "transport_rides"
            referencedColumns: ["id"]
          },
        ]
      }
      transport_rides: {
        Row: {
          agreed_fare: number | null
          assigned_driver_provider_id: string | null
          cancellation_reason: string | null
          cancelled_at: string | null
          commission_rate_snapshot: number | null
          commission_rate_snapshot_at: string | null
          completed_at: string | null
          created_at: string
          destination_label: string
          destination_latitude: number
          destination_longitude: number
          fare_collected: number | null
          governorate_ar: string
          id: string
          passenger_name: string
          passenger_phone: string
          passenger_user_id: string
          pickup_label: string
          pickup_latitude: number
          pickup_longitude: number
          proposed_fare: number
          selected_at: string | null
          status: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          agreed_fare?: number | null
          assigned_driver_provider_id?: string | null
          cancellation_reason?: string | null
          cancelled_at?: string | null
          commission_rate_snapshot?: number | null
          commission_rate_snapshot_at?: string | null
          completed_at?: string | null
          created_at?: string
          destination_label: string
          destination_latitude: number
          destination_longitude: number
          fare_collected?: number | null
          governorate_ar?: string
          id?: string
          passenger_name?: string
          passenger_phone?: string
          passenger_user_id: string
          pickup_label: string
          pickup_latitude: number
          pickup_longitude: number
          proposed_fare: number
          selected_at?: string | null
          status?: string
          updated_at?: string
        }
        Update: {
          agreed_fare?: number | null
          assigned_driver_provider_id?: string | null
          cancellation_reason?: string | null
          cancelled_at?: string | null
          commission_rate_snapshot?: number | null
          commission_rate_snapshot_at?: string | null
          completed_at?: string | null
          created_at?: string
          destination_label?: string
          destination_latitude?: number
          destination_longitude?: number
          fare_collected?: number | null
          governorate_ar?: string
          id?: string
          passenger_name?: string
          passenger_phone?: string
          passenger_user_id?: string
          pickup_label?: string
          pickup_latitude?: number
          pickup_longitude?: number
          proposed_fare?: number
          selected_at?: string | null
          status?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "transport_rides_assigned_driver_provider_id_fkey"
            columns: ["assigned_driver_provider_id"]
            isOneToOne: false
            referencedRelation: "registration_requests"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      provider_financial_account_totals: {
        Row: {
          completed_services: number | null
          confirmed_paid_dughry_commission_total: number | null
          confirmed_paid_orders: number | null
          confirmed_paid_service_value_total: number | null
          dughry_amount_total: number | null
          failed_dughry_commission_total: number | null
          failed_payment_orders: number | null
          failed_service_value_total: number | null
          last_completed_at: string | null
          provider_id: string | null
          provider_name: string | null
          provider_role: string | null
          service_value_total: number | null
          unpaid_dughry_commission_total: number | null
          unpaid_orders: number | null
          unpaid_service_value_total: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      provider_financial_daily_reports: {
        Row: {
          completed_services: number | null
          confirmed_paid_dughry_commission_total: number | null
          confirmed_paid_orders: number | null
          confirmed_paid_service_value_total: number | null
          dughry_amount_total: number | null
          dughry_rate: number | null
          failed_dughry_commission_total: number | null
          failed_payment_orders: number | null
          failed_service_value_total: number | null
          provider_id: string | null
          provider_name: string | null
          provider_role: string | null
          report_date: string | null
          service_value_total: number | null
          unpaid_dughry_commission_total: number | null
          unpaid_orders: number | null
          unpaid_service_value_total: number | null
        }
        ComputedFields: never
        Relationships: []
      }
      provider_financial_weekly_reports: {
        Row: {
          completed_services: number | null
          confirmed_paid_dughry_commission_total: number | null
          confirmed_paid_orders: number | null
          confirmed_paid_service_value_total: number | null
          dughry_amount_total: number | null
          dughry_rate: number | null
          failed_dughry_commission_total: number | null
          failed_payment_orders: number | null
          failed_service_value_total: number | null
          provider_id: string | null
          provider_name: string | null
          provider_role: string | null
          service_value_total: number | null
          unpaid_dughry_commission_total: number | null
          unpaid_orders: number | null
          unpaid_service_value_total: number | null
          week_start: string | null
        }
        ComputedFields: never
        Relationships: []
      }
    }
    Functions: {
      admin_close_transport_period: {
        Args: {
          p_period_end: string
          p_period_start: string
          p_period_type: string
        }
        Returns: string
      }
      admin_delete_provider: {
        Args: { p_provider_id: string }
        Returns: undefined
      }
      admin_review_transport_payment: {
        Args: {
          p_action: string
          p_confirmed_amount?: number
          p_note?: string
          p_submission_id: string
        }
        Returns: undefined
      }
      admin_set_transport_driver_rate: {
        Args: {
          p_agreed?: boolean
          p_driver_provider_id: string
          p_note?: string
          p_rate: number
        }
        Returns: string
      }
      admin_set_transport_driver_restriction: {
        Args: {
          p_driver_provider_id: string
          p_reason?: string
          p_restricted: boolean
        }
        Returns: undefined
      }
      cancel_professional_service_booking: {
        Args: { p_order_id: string }
        Returns: Json
      }
      cancel_transport_ride: {
        Args: { p_reason?: string; p_ride_id: string }
        Returns: undefined
      }
      close_clothing_financial_period: {
        Args: { p_period_start: string; p_period_type: string }
        Returns: number
      }
      close_electrical_appliances_financial_period: {
        Args: { p_period_start: string; p_period_type: string }
        Returns: number
      }
      close_home_tools_financial_period: {
        Args: { p_period_start: string; p_period_type: string }
        Returns: number
      }
      close_provider_department_financial_period: {
        Args: {
          p_category_key: string
          p_period_start: string
          p_period_type: string
        }
        Returns: number
      }
      close_provider_financial_period: {
        Args: { p_period_start: string; p_period_type: string }
        Returns: number
      }
      close_spare_parts_financial_period: {
        Args: { p_period_start: string; p_period_type: string }
        Returns: number
      }
      complete_transport_ride: {
        Args: { p_fare_collected: number; p_ride_id: string }
        Returns: undefined
      }
      confirm_customer_order_payment: {
        Args: { p_order_id: string }
        Returns: Json
      }
      confirm_customer_order_received: {
        Args: { p_order_id: string }
        Returns: Json
      }
      confirm_professional_service_completion: {
        Args: { p_order_id: string }
        Returns: Json
      }
      confirm_professional_service_customer_payment: {
        Args: { p_order_id: string }
        Returns: Json
      }
      confirm_professional_service_provider_payment: {
        Args: { p_order_id: string }
        Returns: Json
      }
      confirm_transport_commission_rate: {
        Args: { p_rate_id: string }
        Returns: undefined
      }
      create_customer_order: {
        Args: {
          p_address_text: string
          p_governorate_ar: string
          p_items: Json
          p_latitude: number
          p_longitude: number
          p_order_id: string
          p_summary_text: string
          p_total_amount: number
        }
        Returns: Json
      }
      create_customer_orders_for_providers: {
        Args: {
          p_address_text: string
          p_governorate_ar: string
          p_items: Json
          p_latitude: number
          p_longitude: number
          p_order_id_prefix: string
        }
        Returns: Json
      }
      create_customer_professional_bookings: {
        Args: {
          p_address_text: string
          p_governorate_ar: string
          p_items: Json
          p_latitude: number
          p_longitude: number
          p_modes: Json
          p_notes?: string
          p_order_id_prefix: string
          p_scheduled_at: string
        }
        Returns: Json
      }
      create_transport_ride: {
        Args: {
          p_destination_label: string
          p_destination_latitude: number
          p_destination_longitude: number
          p_governorate_ar: string
          p_pickup_label: string
          p_pickup_latitude: number
          p_pickup_longitude: number
          p_proposed_fare: number
        }
        Returns: string
      }
      is_dughry_department_admin: {
        Args: { p_department_key: string }
        Returns: boolean
      }
      is_dughry_owner_admin: {
        Args: Record<PropertyKey, never>
        Returns: boolean
      }
      is_google_authenticated: {
        Args: Record<PropertyKey, never>
        Returns: boolean
      }
      marketplace_confirm_purchase_completion: {
        Args: { p_request_id: string }
        Returns: string
      }
      marketplace_create_purchase_request: {
        Args: { p_listing_id: string }
        Returns: string
      }
      marketplace_respond_purchase_request: {
        Args: { p_accept: boolean; p_request_id: string }
        Returns: undefined
      }
      review_clothing_order: {
        Args: { p_decision: string; p_order_id: string }
        Returns: Json
      }
      review_electrical_appliances_order: {
        Args: { p_decision: string; p_order_id: string }
        Returns: Json
      }
      review_home_tools_order: {
        Args: { p_decision: string; p_order_id: string }
        Returns: Json
      }
      review_spare_parts_order: {
        Args: { p_decision: string; p_order_id: string }
        Returns: Json
      }
      select_transport_ride_offer: {
        Args: { p_offer_id: string }
        Returns: string
      }
      set_customer_order_service_schedule: {
        Args: {
          p_notes?: string
          p_order_id: string
          p_scheduled_at: string
          p_service_mode: string
        }
        Returns: undefined
      }
      set_customer_orders_service_schedule: {
        Args: {
          p_modes: Json
          p_notes?: string
          p_order_ids: string[]
          p_scheduled_at: string
        }
        Returns: number
      }
      submit_customer_order_review: {
        Args: { p_order_id: string; p_rating: number; p_review_text?: string }
        Returns: Json
      }
      submit_transport_payment: {
        Args: {
          p_amount: number
          p_channel: string
          p_note?: string
          p_reference?: string
        }
        Returns: string
      }
      submit_transport_ride_offer: {
        Args: { p_message?: string; p_offered_fare: number; p_ride_id: string }
        Returns: string
      }
      update_merchant_order_status: {
        Args: { p_action: string; p_order_id: string }
        Returns: Json
      }
      update_professional_service_booking: {
        Args: { p_action: string; p_order_id: string }
        Returns: Json
      }
      update_transport_driver_location: {
        Args: {
          p_accuracy_meters?: number
          p_heading?: number
          p_latitude: number
          p_longitude: number
        }
        Returns: undefined
      }
      update_transport_ride_status: {
        Args: { p_next_status: string; p_ride_id: string }
        Returns: undefined
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {},
  },
} as const
